"""Gemini over Antigravity Cloud Code, without patching LiteLLM.

Protocol reference: can1357/oh-my-pi@v19.0.0, google-gemini-cli.ts and
registry/oauth/google-antigravity.ts (MIT). Gemini conversion stays in LiteLLM.
Run this file with `login` inside the LiteLLM Python environment to connect.
"""

from __future__ import annotations

import asyncio
import base64
import copy
import fcntl
import hashlib
import json
import os
import secrets
import stat
import sys
import tempfile
import time
import urllib.parse
import uuid
from collections.abc import AsyncIterator, Iterator
from functools import cache
from pathlib import Path
from typing import Any, NamedTuple

import httpx
from litellm import CustomLLM, ModelResponse
from litellm.litellm_core_utils.prompt_templates.image_handling import (
    async_inline_remote_media,
)
from litellm.llms.custom_llm import CustomLLMError
from litellm.llms.gemini.chat.transformation import GoogleAIStudioGeminiConfig
from litellm.llms.vertex_ai.common_utils import build_vertex_schema
from litellm.llms.vertex_ai.gemini.transformation import transform_request_body
from litellm.llms.vertex_ai.gemini.vertex_and_google_ai_studio_gemini import (
    ModelResponseIterator,
    VertexGeminiConfig,
)

ENDPOINT = "https://daily-cloudcode-pa.googleapis.com"
TOKEN_URL = "https://oauth2.googleapis.com/token"
# The interactive consumer login is a confidential OAuth client (measured
# 2026-12-29 against agy 1.6.3: `agy login --no-browser` uses the
# apps.googleusercontent.com id and the flexible-api scope). The token
# endpoint rejects a secret-less exchange, so the id and secret come from
# SOPS secrets via the environment, like the old provider. The metadata
# URL at https://antigravity.google/oauth/client-metadata.json is a
# public-client document Google does not authorize for this flow.
# The old multi-scope set is rejected by loadCodeAssist eligibility
# ("Client does not support Google TOS").
REDIRECT_URI = "https://antigravity.google/oauth-callback"
SCOPES = "https://www.googleapis.com/auth/flexible-api"
SKIP_SIGNATURE = "skip_thought_signature_validator"
ENCODED_SKIP_SIGNATURE = base64.b64encode(SKIP_SIGNATURE.encode()).decode()
# Antigravity's Gemini location gate rejects lumine's Azure IPv6 egress while
# accepting its IPv4 egress from the same region (measured 2026-11-18). httpx's
# async transport prefers IPv6, so bind every Google request to IPv4.
IPV4 = "0.0.0.0"

# Google answers 429 RESOURCE_EXHAUSTED to some system text even with quota left
# (measured 2026-11-21); the same text in a user turn passes. The system
# instruction is therefore folded into the first user content and never sent
# as a separate systemInstruction field.

def _http() -> httpx.Client:
    return httpx.Client(transport=httpx.HTTPTransport(local_address=IPV4), timeout=30)


def _credential_path() -> Path:
    return (
        Path(
            os.environ.get(
                "ANTIGRAVITY_TOKEN_DIR", str(Path.home() / ".config/antigravity")
            )
        )
        / "credentials.json"
    )


def _headers(token: str, account_track: str | None = None) -> dict[str, str]:
    headers = {
        "Authorization": f"Bearer {token}",
        "User-Agent": os.environ["ANTIGRAVITY_USER_AGENT"],
        "Accept-Encoding": "gzip",
    }
    # Generation methods require the account track, matching agy's
    # setAccountTrackAndQuotaProjectHeaders; without it they return 403
    # PERMISSION_DENIED, while read-only methods accept no track.
    if account_track is not None:
        headers["X-Aicode-Account-Track"] = account_track
    return headers


# Terminal account-disable reasons (Google ErrorInfo) and message fragments
# that mean the subscription is gone, not merely rate-limited. A 403 with
# either is quarantined: every later request fails locally until login.
_TERMINAL_REASONS = frozenset(
    {
        "TOS_VIOLATION",
        "VALIDATION_REQUIRED",
        "ACCOUNT_SUSPENDED",
        "ACCOUNT_DISABLED",
        "SERVICE_DISABLED",
    }
)
_TERMINAL_MESSAGE_FRAGMENTS = (
    "violation of terms of service",
    "disabled in this account",
)
# A 429 with no Retry-After, no details at all (hence no RetryInfo or quota
# detail) is a bare cooldown signal, not an error worth retrying blindly.
_BARE_429_COOLDOWN_SECONDS = 60
# Agent self-identification phrases, longest first so "Claude Code" wins
# over "Claude". Only neutralized on identity-sounding lines.
_IDENTITY_PHRASES = (
    "GitHub Copilot",
    "VS Code Copilot",
    "Claude Code",
    "Gemini CLI",
    "OpenCode",
    "Windsurf",
    "Continue",
    "Cursor",
    "Cline",
    "Aider",
    "ChatGPT",
    "Antigravity",
    "Claude",
)
_ZERO_WIDTH = frozenset("\u200b\u200c\u200d\u200e\u200f\ufeff\u2060")


def _parse_error(body: str | dict) -> dict | None:
    """Return Google's error object, or None when the body is not one."""
    try:
        parsed = json.loads(body) if isinstance(body, str) else body
        error = (parsed[0] if isinstance(parsed, list) else parsed)["error"]
    except (ValueError, KeyError, IndexError, TypeError, AttributeError):
        return None
    return error if isinstance(error, dict) else None


def _error_info(body: str | dict) -> tuple[str | None, list[dict], dict]:
    """Extract (reason, details, url metadata) from a parsed Google error."""
    error = _parse_error(body)
    if error is None:
        return None, [], {}
    reason = error.get("status") or error.get("reason")
    details: list[dict] = []
    urls: dict[str, str] = {}
    for detail in error.get("details") or []:
        if not isinstance(detail, dict):
            continue
        details.append(detail)
        if str(detail.get("@type")).endswith("google.rpc.ErrorInfo"):
            reason = detail.get("reason") or reason
        metadata = detail.get("metadata")
        if isinstance(metadata, dict):
            for key, value in metadata.items():
                if isinstance(value, str) and value:
                    if key in ("appeal_url", "appealUrl"):
                        urls["appeal_url"] = value
                    elif key in ("validation_url", "validationUrl"):
                        urls["validation_url"] = value
    return reason, details, urls


def _error(
    status: int, headers: httpx.Headers | None, body: str | dict
) -> CustomLLMError:
    """Preserve Google's status, reason and message; surface Retry-After."""
    message = body.strip() if isinstance(body, str) else "Google stream error"
    reason, _details, urls = _error_info(body)
    parsed = _parse_error(body)
    if parsed is not None:
        message = parsed.get("message") or message
    if reason:
        message = f"{reason}: {message}"
    for label, key in (("appeal", "appeal_url"), ("validation", "validation_url")):
        if urls.get(key):
            message += f" ({label}: {urls[key]})"
    seconds = (headers.get("retry-after") if headers else "") or ""
    if seconds.isdigit() and int(seconds) > 0:
        message += f" (retry after {int(seconds)}s)"
    return CustomLLMError(status, f"Antigravity: {message}")


def _marker_path(name: str) -> Path:
    return _credential_path().parent / name


def _write_marker(name: str, payload: dict) -> None:
    # _save writes via mkstemp (0600) and atomically replaces the target.
    path = _marker_path(name)
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    _save(path, payload)


def _read_marker(name: str) -> dict | None:
    path = _marker_path(name)
    try:
        data = json.loads(path.read_text())
    except (OSError, ValueError):
        return None
    return data if isinstance(data, dict) else None


def _disabled_marker() -> dict | None:
    return _read_marker(".disabled")


def _clear_disabled_marker() -> None:
    try:
        _marker_path(".disabled").unlink()
    except FileNotFoundError:
        pass


def _is_terminal_403(status: int, body: str | dict) -> str | None:
    """Return the terminal reason for a 403, or None if it is recoverable."""
    if status != 403:
        return None
    reason, _details, _urls = _error_info(body)
    parsed = _parse_error(body)
    message = (parsed or {}).get("message") or ""
    if reason in _TERMINAL_REASONS or any(
        fragment in message.lower() for fragment in _TERMINAL_MESSAGE_FRAGMENTS
    ):
        return reason or "ACCOUNT_DISABLED"
    return None


def _record_error_side_effects(
    status: int, headers: httpx.Headers | None, body: str | dict
) -> None:
    """Quarantine a terminal 403 or record a bare-429 cooldown.

    _error stays a pure parser; this is the only place error handling
    touches the filesystem, and _check / _generate call it before raising.
    """
    if status == 403:
        reason = _is_terminal_403(status, body)
        if reason is not None:
            _reason, _details, urls = _error_info(body)
            _write_marker(
                ".disabled",
                {
                    "reason": reason,
                    "disabled_at": time.strftime(
                        "%Y-%m-%dT%H:%M:%SZ", time.gmtime()
                    ),
                    "message": (_parse_error(body) or {}).get("message"),
                    **urls,
                },
            )
        return
    if status == 429:
        retry_after = (headers.get("retry-after") if headers else "") or ""
        if retry_after:
            return  # A scheduled retry is raised as before, not quarantined.
        _reason, details, _urls = _error_info(body)
        if not details:
            _write_marker(
                ".cooldown",
                {"until": time.time() + _BARE_429_COOLDOWN_SECONDS},
            )


def _raise_if_disabled() -> None:
    marker = _disabled_marker()
    if marker is None:
        return
    reason = marker.get("reason") or "ACCOUNT_DISABLED"
    url = marker.get("appeal_url") or marker.get("validation_url")
    message = f"Antigravity account disabled: {reason}"
    if url:
        message += f" ({url})"
    raise CustomLLMError(403, message)


def _raise_if_cooldown() -> None:
    marker = _read_marker(".cooldown")
    if marker is None:
        return
    until = marker.get("until")
    if not isinstance(until, (int, float)) or until <= time.time():
        try:
            _marker_path(".cooldown").unlink()
        except FileNotFoundError:
            pass
        return
    raise CustomLLMError(
        429, f"Antigravity cooldown active; retry after {int(until - time.time()) + 1}s"
    )


def _check(response: httpx.Response) -> dict:
    if response.is_error:
        _record_error_side_effects(response.status_code, response.headers, response.text)
        raise _error(response.status_code, response.headers, response.text)
    result = response.json()
    if "error" in result:
        raise _error(502, response.headers, result)
    return result


def _client_credentials() -> dict[str, str]:
    try:
        return {
            "client_id": os.environ["ANTIGRAVITY_OAUTH_CLIENT_ID"],
            "client_secret": os.environ["ANTIGRAVITY_OAUTH_CLIENT_SECRET"],
        }
    except KeyError as missing:
        raise CustomLLMError(
            500, f"Antigravity OAuth client is not configured: {missing}"
        ) from None


def _token(**fields: str) -> dict:
    with _http() as client:
        return _check(
            client.post(TOKEN_URL, data={**_client_credentials(), **fields})
        )


def _refresh_token(refresh_token: str) -> dict:
    result = _token(grant_type="refresh_token", refresh_token=refresh_token)
    result.setdefault("refresh_token", refresh_token)
    return result


def _control(client: httpx.Client, method: str, token: str, body: dict) -> dict:
    return _check(
        client.post(f"{ENDPOINT}/v1internal:{method}", json=body, headers=_headers(token))
    )


# Effort suffixes that turn a family into a SKU, e.g. gemini-4-neon-xhigh.
_EFFORTS = ("minimal", "low", "medium", "high", "xhigh")


def _catalog(client: httpx.Client, token: str, project: str) -> dict:
    result = _control(client, "fetchAvailableModels", token, {"project": project})
    groups = {
        family: [level["thinkingSuffix"] for level in group["supportedThinkingLevels"]]
        for family, group in result.get("groupedModels", {}).items()
    }
    if not groups:
        # agy 1.6.3's fetchAvailableModels omits groupedModels; derive the
        # family -> efforts map from the model ids themselves.
        for model_id in result.get("models", {}):
            for effort in _EFFORTS:
                if model_id.endswith(f"-{effort}"):
                    groups.setdefault(model_id[: -len(effort) - 1], [])
                    if effort not in groups[model_id[: -len(effort) - 1]]:
                        groups[model_id[: -len(effort) - 1]].append(effort)
                    break
        for efforts in groups.values():
            efforts.sort(key=_EFFORTS.index)
    return {
        "models": result["models"],
        # agy selects a family's SKU by effort suffix, e.g. gemini-4-neon-xhigh.
        "groups": groups,
        "default": result.get("defaultAgentModelId", ""),
        "fetched_at": time.time(),
    }


def _route(catalog: dict, family: str, effort: str | None) -> tuple[str, dict | None]:
    efforts = catalog["groups"].get(family)
    if efforts is None:
        wire = family
    else:
        if effort is None:
            # agy defaults to the account default's effort within its family, else medium.
            default = catalog["default"]
            effort = default.removeprefix(f"{family}-") if default.startswith(f"{family}-") else "medium"
        if effort not in efforts:
            raise CustomLLMError(
                400, f"{family} has no {effort!r} effort (available: {', '.join(efforts)})"
            )
        wire = f"{family}-{effort}"
    profile = catalog["models"].get(wire)
    if not profile or profile.get("disabled") or profile.get("isInternal"):
        return wire, None
    return wire, profile


def _project(client: httpx.Client, token: str) -> str:
    metadata = {"ideType": "ANTIGRAVITY"}
    result = _control(client, "loadCodeAssist", token, {"metadata": metadata})
    project = result.get("cloudaicompanionProject")
    if project and not result.get("paidTier"):
        result = _control(
            client,
            "loadCodeAssist",
            token,
            {"metadata": metadata, "cloudaicompanionProject": project},
        )
    if not result.get("currentTier"):
        # Onboard onto the first allowed tier rather than assuming free-tier.
        # A standard-tier account lists free-tier as ineligible
        # (GOOGLE_TOS_NOT_SUPPORTED_BY_CLIENT); onboarding standard-tier
        # succeeds and serves fetchAvailableModels/streamGenerateContent
        # with an empty project.
        allowed = [
            tier.get("id")
            for tier in result.get("allowedTiers", [])
            if isinstance(tier.get("id"), str) and tier.get("id")
        ]
        if not allowed:
            for tier in result.get("ineligibleTiers", []):
                if tier.get("tierId") == "free-tier" and tier.get("reasonMessage"):
                    raise CustomLLMError(
                        403, f"{tier['reasonMessage']} {tier.get('validationUrl', '')}"
                    )
            raise CustomLLMError(
                403, "Antigravity returned no allowed tier for this account"
            )
        operation = _control(
            client,
            "onboardUser", token, {"metadata": metadata, "tierId": allowed[0]}
        )
        deadline = time.monotonic() + 30
        while not operation.get("done"):
            if time.monotonic() >= deadline:
                raise CustomLLMError(504, "Antigravity onboarding timed out")
            time.sleep(1)
            operation = _check(
                client.get(
                    f"{ENDPOINT}/v1internal/{operation['name']}",
                    headers=_headers(token),
                )
            )
        if operation.get("error"):
            raise CustomLLMError(403, json.dumps(operation["error"]))
    project = _control(client, "loadCodeAssist", token, {"metadata": metadata}).get(
        "cloudaicompanionProject"
    )
    # standard-tier accounts have no server-side cloudaicompanionProject;
    # generation accepts an empty project once the account-track header
    # is sent. A named local id (agy's default-cli-project) is CLI
    # bookkeeping only.
    return project if isinstance(project, str) else ""


def _save(path: Path, credentials: dict) -> None:
    fd, name = tempfile.mkstemp(prefix=".credentials-", dir=path.parent)
    try:
        with os.fdopen(fd, "w") as stream:
            json.dump(credentials, stream)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(name, path)
    finally:
        if os.path.exists(name):
            os.unlink(name)


def _credentials(refresh_catalog: bool = False, force_refresh: bool = False) -> dict:
    # Quarantine first: a terminal 403 must fail locally, before any
    # refresh or catalog network call. Refresh success does not clear it.
    _raise_if_disabled()
    _raise_if_cooldown()
    path = _credential_path()
    if not path.exists():
        raise CustomLLMError(
            401, "Antigravity is not connected; run antigravity_provider.py login"
        )
    if stat.S_IMODE(path.stat().st_mode) & 0o077:
        raise CustomLLMError(401, "Antigravity credentials.json must have mode 0600")
    # Google may rotate refresh tokens. Serialize read/refresh/replace across workers.
    lock_fd = os.open(path.parent / ".lock", os.O_CREAT | os.O_RDWR, 0o600)
    with os.fdopen(lock_fd, "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        credentials = json.loads(path.read_text())
        stale = "catalog" not in credentials or refresh_catalog
        if force_refresh or credentials["expires_at"] <= time.time() + 60:
            result = _refresh_token(credentials["refresh_token"])
            credentials.update(
                access_token=result["access_token"],
                refresh_token=result["refresh_token"],
                expires_at=time.time() + result["expires_in"],
            )
            # A catalog outage must not discard a newly rotated refresh token.
            _save(path, credentials)
            stale = True
        if stale:
            with _http() as client:
                credentials["catalog"] = _catalog(
                    client, credentials["access_token"], credentials["project"]
                )
            credentials.pop("models", None)
            _save(path, credentials)
        return credentials


def _start_login() -> None:
    print(
        "Warning: Google has suspended Antigravity accounts for third-party OAuth use.",
        file=sys.stderr,
    )
    verifier = secrets.token_urlsafe(48)
    challenge = (
        base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest())
        .decode()
        .rstrip("=")
    )
    state = secrets.token_urlsafe(32)
    path = _credential_path().parent / ".oauth.json"
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    _save(path, {"state": state, "verifier": verifier})
    params = {
        "client_id": _client_credentials()["client_id"],
        "redirect_uri": REDIRECT_URI,
        "response_type": "code",
        "scope": SCOPES,
        "access_type": "offline",
        "prompt": "consent",
        "state": state,
        "code_challenge": challenge,
        "code_challenge_method": "S256",
    }
    print(
        "Open this URL, then paste the authorization code or full callback URL:",
        flush=True,
    )
    print(
        "https://accounts.google.com/o/oauth2/v2/auth?"
        + urllib.parse.urlencode(params, quote_via=urllib.parse.quote),
        flush=True,
    )


def _finish_login() -> None:
    pending_path = _credential_path().parent / ".oauth.json"
    if stat.S_IMODE(pending_path.stat().st_mode) & 0o077:
        raise ValueError("Antigravity .oauth.json must have mode 0600")
    pending = json.loads(pending_path.read_text())
    result = pending.get("tokens")
    if result is None:
        code = input("Authorization code or callback URL: ").strip()
        callback = urllib.parse.urlsplit(code)
        if callback.scheme or callback.netloc:
            if callback._replace(query="", fragment="").geturl() != REDIRECT_URI:
                raise ValueError("Unexpected Antigravity OAuth callback URL")
            query = urllib.parse.parse_qs(callback.query)
            if not secrets.compare_digest(query.get("state", [""])[0], pending["state"]):
                raise ValueError("OAuth state mismatch")
            if "error" in query:
                raise ValueError(query["error"][0])
            code = query.get("code", [""])[0]
        if not code:
            raise ValueError("Missing OAuth authorization code")
        result = _token(
            grant_type="authorization_code",
            code=code,
            code_verifier=pending["verifier"],
            redirect_uri=REDIRECT_URI,
        )
        pending.pop("verifier")
        pending.update(tokens=result, expires_at=time.time() + result["expires_in"])
        # Authorization codes are single-use: retain the token before any
        # account/project/catalog call that can reject access or time out.
        _save(pending_path, pending)
    elif pending["expires_at"] <= time.time() + 60:
        result = _refresh_token(result["refresh_token"])
        pending.update(tokens=result, expires_at=time.time() + result["expires_in"])
        _save(pending_path, pending)
    try:
        with _http() as client:
            project = _project(client, result["access_token"])
            catalog = _catalog(client, result["access_token"], project)
    except CustomLLMError as error:
        raise CustomLLMError(
            error.status_code,
            f"{error.message}\nOAuth credentials retained in the private pending login file. "
            "After resolving account access, run login --finish again.",
        ) from error
    credentials = {
        "refresh_token": result["refresh_token"],
        "access_token": result["access_token"],
        "expires_at": pending["expires_at"],
        "project": project,
        "catalog": catalog,
    }
    path = _credential_path()
    lock_fd = os.open(path.parent / ".lock", os.O_CREAT | os.O_RDWR, 0o600)
    with os.fdopen(lock_fd, "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        _save(path, credentials)
    pending_path.unlink()
    # Only a successful login clears the quarantine; refresh/catalog paths
    # above never reach here.
    _clear_disabled_marker()
    print(f"Connected; credentials saved to {path}. Gemini models and efforts:")
    for family, efforts in sorted(catalog["groups"].items()):
        if family.startswith("gemini-"):
            print(f"  {family}: {', '.join(efforts)}")


def _camel_request(body: dict) -> dict:
    """Normalize proto fields only: never rename tool arguments or schema properties."""
    rename = {
        "system_instruction": "systemInstruction",
        "function_call": "functionCall",
        "function_response": "functionResponse",
        "function_declarations": "functionDeclarations",
        "inline_data": "inlineData",
        "file_data": "fileData",
        "mime_type": "mimeType",
        "file_uri": "fileUri",
        "max_output_tokens": "maxOutputTokens",
        "stop_sequences": "stopSequences",
        "candidate_count": "candidateCount",
        "response_mime_type": "responseMimeType",
        "response_schema": "responseSchema",
        "response_json_schema": "responseJsonSchema",
        "top_p": "topP",
        "top_k": "topK",
        "allowed_function_names": "allowedFunctionNames",
    }
    opaque = {
        "args",
        "response",
        "parameters",
        "parametersJsonSchema",
        "responseSchema",
        "responseJsonSchema",
    }

    def convert(value: Any) -> Any:
        if isinstance(value, list):
            return [convert(v) for v in value]
        if not isinstance(value, dict):
            return value
        result = {}
        for key, item in value.items():
            key = rename.get(key, key)
            result[key] = item if key in opaque else convert(item)
        return result

    return convert(body)


class _Turn(NamedTuple):
    session: str
    agent: str
    trajectory: str
    step: int
    index: int
    previous: str
    key: str | None


@cache
def _session_store():
    # Share one thread-safe connection pool across the async and sync bridges.
    from redis import Redis

    return Redis.from_url(os.environ["REDIS_URL"], decode_responses=True, socket_timeout=2)


def _begin_turn(logging_obj: Any, project: str, steps: int) -> _Turn:
    sid = getattr(logging_obj, "litellm_session_id", None)
    metadata = (getattr(logging_obj, "litellm_params", None) or {}).get("metadata") or {}
    principal = metadata.get("user_api_key_hash")  # populated by LiteLLM proxy auth
    seed = _Turn(f"-{secrets.randbits(63) or 1}", str(uuid.uuid4()), str(uuid.uuid4()), steps, 0, "", None)
    if not sid or not principal:
        # Stateless calls have no trustworthy owner/session pair. Never join on prompt text.
        return seed
    scope = json.dumps([project, principal, sid], separators=(",", ":")).encode()
    key = "litellm.antigravity.turn:" + hashlib.sha256(scope).hexdigest()
    # One allocation per envelope, atomic even across LiteLLM workers. Expire idle sessions.
    session, agent, trajectory, step, index, previous = _session_store().eval(
        """
        local k = KEYS[1]
        if redis.call('EXISTS', k) == 0 then
            redis.call('HSET', k, 'session', ARGV[1], 'agent', ARGV[2], 'trajectory', ARGV[3])
        end
        local step = math.max(tonumber(ARGV[4]), tonumber(redis.call('HGET', k, 'step') or 0) + 1)
        redis.call('HSET', k, 'step', step)
        local index = redis.call('HINCRBY', k, 'count', 1) - 1
        redis.call('EXPIRE', k, 86400)
        return {redis.call('HGET', k, 'session'), redis.call('HGET', k, 'agent'),
                redis.call('HGET', k, 'trajectory'), step, index, redis.call('HGET', k, 'previous') or ''}
        """, 1, key, seed.session, seed.agent, seed.trajectory, steps,
    )
    return _Turn(session, agent, trajectory, step, index, previous, key)


def _finish_turn(turn: _Turn, response_id: str) -> None:
    # An older concurrent stream (or an expired session) must not overwrite a newer result.
    _session_store().eval(
        """
        if redis.call('HGET', KEYS[1], 'trajectory') == ARGV[1]
            and tonumber(redis.call('HGET', KEYS[1], 'completed') or -1) < tonumber(ARGV[2]) then
            redis.call('HSET', KEYS[1], 'completed', ARGV[2], 'previous', ARGV[3])
        end
        """, 1, turn.key, turn.trajectory, turn.index, response_id,
    )


def _scrub_text(text: str) -> str:
    """Normalize text only: zero-width chars, unicode spaces, and agent identity."""
    out = "".join(ch for ch in text if ch not in _ZERO_WIDTH)
    # NBSP and other unicode spaces become ASCII spaces.
    out = "".join(" " if ch.isspace() and ch != " " and ord(ch) > 127 else ch for ch in out)
    lines = []
    for line in out.splitlines():
        if "x-anthropic-billing-header" in line.lower():
            continue
        if _is_identity_line(line):
            for phrase in _IDENTITY_PHRASES:
                if phrase in line:
                    line = line.replace(phrase, "assistant")
        lines.append(line)
    return "\n".join(lines)


def _is_identity_line(line: str) -> bool:
    lower = line.strip().lower()
    if not lower:
        return False
    if lower.startswith(("you are ", "you're ", "i am ", "i'm ", "this is ", "the assistant is ", "agent: ")):
        return True
    if lower.startswith(("system", "assistant", "identity")) and "is" in lower:
        return True
    # A bare name/role lead-in ("Claude Code is ...", "Claude Code:"), not
    # prose that merely mentions a name ("Claude Code mentioned ...").
    for phrase in _IDENTITY_PHRASES:
        head = phrase.lower()
        if lower == head or lower.startswith(head + " ") or lower.startswith(head + ":"):
            rest = lower[len(head):].strip(" :")
            if not rest or rest.startswith(("is ", "are ", "was ", "here", "the ")):
                return True
    return False


def _scrub_contents(contents: list) -> None:
    """Scrub only 'text' parts; never tool names or function payloads."""
    for content in contents or []:
        if not isinstance(content, dict):
            continue
        for part in content.get("parts", []):
            if isinstance(part, dict) and isinstance(part.get("text"), str):
                part["text"] = _scrub_text(part["text"])


class AntigravityProvider(CustomLLM):
    async def _request(
        self, model: str, messages: list, optional_params: dict, logging_obj: Any = None
    ) -> tuple[dict, dict, _Turn]:
        effort = optional_params.get("reasoning_effort")
        if isinstance(effort, dict):
            effort = effort.get("effort")
        credentials = await asyncio.to_thread(_credentials)
        wire, profile = _route(credentials["catalog"], model, effort)
        if profile is None:
            # Entitlements change between token refreshes; recheck the live roster.
            credentials = await asyncio.to_thread(_credentials, True)
            wire, profile = _route(credentials["catalog"], model, effort)
            if profile is None:
                raise CustomLLMError(404, f"Antigravity account does not serve {wire}")
        grouped = model in credentials["catalog"]["groups"]
        params = {
            k: v
            for k, v in optional_params.items()
            if k not in ("stream", "stream_options")
            and v is not None
            # Grouped families encode effort in the SKU; LiteLLM rejects xhigh.
            and not (grouped and k == "reasoning_effort")
        }
        mapped = GoogleAIStudioGeminiConfig().map_openai_params(
            non_default_params=params, optional_params={}, model=model, drop_params=True
        )
        schema = mapped.pop("response_json_schema", None)
        if schema is not None:
            # CCA ignores responseJsonSchema and returns fenced, unconstrained text;
            # it enforces the OpenAPI-style responseSchema.
            mapped["response_schema"] = build_vertex_schema(
                parameters=schema, add_property_ordering=True
            )
        # The Gemini transform mutates messages and may synchronously fetch media.
        inlined = await async_inline_remote_media(copy.deepcopy(messages))
        body = _camel_request(
            transform_request_body(
                messages=inlined,
                model=model,
                optional_params=mapped,
                custom_llm_provider="gemini",
                litellm_params={},
                cached_content=None,
            )
        )
        instruction = body.get("systemInstruction")
        if instruction:
            texts = [part["text"] for part in instruction.get("parts", []) if "text" in part]
            if texts:
                system_text = "\n\n".join(texts)
                target = next((c for c in body["contents"] if c.get("role") == "user"), None)
                if target is None:
                    body["contents"].insert(0, {"role": "user", "parts": [{"text": system_text}]})
                else:
                    target.setdefault("parts", []).insert(0, {"text": system_text})
            body.pop("systemInstruction")
        _scrub_contents(body["contents"])
        for content in body["contents"]:
            for part in content.get("parts", []):
                if "functionCall" in part:
                    # CCA uses positional function responses and the literal bypass sentinel.
                    part["functionCall"].pop("id", None)
                    if part.get("thoughtSignature") == ENCODED_SKIP_SIGNATURE:
                        part["thoughtSignature"] = SKIP_SIGNATURE
                if "functionResponse" in part:
                    part["functionResponse"].pop("id", None)
        # agy counts Gemini contents, so system messages are not steps.
        step = max(1, len(body["contents"]))
        if body.get("tools"):
            body.setdefault(
                "toolConfig", {"functionCallingConfig": {"mode": "VALIDATED"}}
            )
            mode = body["toolConfig"].get("functionCallingConfig", {}).get("mode")
            if mode == "NONE":
                # CCA Gemini ignores NONE; withholding tools enforces no calls.
                body.pop("tools")
                body.pop("toolConfig")
            elif mode == "ANY":
                # CCA also ignores ANY unless the tool-only turn is stated in text.
                body["contents"].append(
                    {
                        "role": "user",
                        "parts": [
                            {
                                "text": "TOOL-ONLY TURN. This turn accepts a tool call and nothing else; "
                                "a text reply here is discarded unread and you will be re-prompted. "
                                "Emit the tool call now.\n"
                            }
                        ],
                    }
                )
        generation = body.setdefault("generationConfig", {})
        if generation.get("candidateCount", 1) != 1:
            raise CustomLLMError(400, "Antigravity supports one candidate per request")
        if profile.get("maxOutputTokens"):
            generation["maxOutputTokens"] = profile["maxOutputTokens"]
        thinking = generation.setdefault("thinkingConfig", {"includeThoughts": True})
        if grouped and profile.get("thinkingLevel") is not None:
            level = profile["thinkingLevel"]
            thinking.pop("thinkingBudget", None)
            # agy names LOW/MEDIUM/HIGH and sends other levels (xhigh = 100) as numbers.
            thinking["thinkingLevel"] = {1: "LOW", 2: "MEDIUM", 3: "HIGH"}.get(level, level)
        elif "thinkingLevel" in thinking:
            # CCA's ThinkingLevel enum is uppercase; LiteLLM maps efforts to lowercase.
            thinking["thinkingLevel"] = thinking["thinkingLevel"].upper()
        turn = await asyncio.to_thread(_begin_turn, logging_obj, credentials["project"], step)
        body["sessionId"] = turn.session
        labels = {"cascade_id": turn.agent, "last_step_index": str(turn.step - 1)}
        if turn.previous:
            labels["last_execution_id"] = turn.previous
        if profile.get("model"):
            labels["model_enum"] = profile["model"]
        labels.update(
            request_id=f"{turn.trajectory}-{turn.index}",
            root_cascade_id=turn.agent,
            trajectory_id=turn.trajectory,
            used_claude="false",
            used_claude_conservative="false",
            used_non_gemini_model="false",
        )
        body["labels"] = labels
        return credentials, {
            "project": credentials["project"],
            "requestId": f"agent/{turn.agent}/{int(time.time() * 1000)}/{turn.trajectory}/{turn.step}",
            "request": body,
            "model": wire,
            "userAgent": "antigravity",
            "requestType": "agent",
        }, turn

    async def _generate(
        self,
        model: str,
        messages: list,
        optional_params: dict,
        timeout: Any = None,
        logging_obj: Any = None,
        **kwargs: Any,
    ) -> AsyncIterator:
        credentials, envelope, turn = await self._request(model, messages, optional_params, logging_obj)
        async with httpx.AsyncClient(
            transport=httpx.AsyncHTTPTransport(local_address=IPV4),
            timeout=timeout or 600,
        ) as client:
            async with client.stream(
                "POST",
                f"{ENDPOINT}/v1internal:streamGenerateContent?alt=sse",
                json=envelope,
                headers=_headers(credentials["access_token"], account_track="consumer"),
            ) as response:
                if response.is_error:
                    await response.aread()
                    _record_error_side_effects(response.status_code, response.headers, response.text)
                    error = _error(response.status_code, response.headers, response.text)
                    if error.status_code != 401:
                        raise error
                    # A token can be rotated by another worker between
                    # _credentials and this request; refresh once and retry.
                    credentials = await asyncio.to_thread(
                        _credentials, force_refresh=True
                    )
                    async with client.stream(
                        "POST",
                        f"{ENDPOINT}/v1internal:streamGenerateContent?alt=sse",
                        json=envelope,
                        headers=_headers(
                            credentials["access_token"], account_track="consumer"
                        ),
                    ) as retry:
                        if retry.is_error:
                            await retry.aread()
                            _check(retry)
                        async for item in self._consume_stream(retry, turn):
                            yield item
                        return
                async for item in self._consume_stream(response, turn):
                    yield item

    async def _consume_stream(
        self, response: httpx.Response, turn: _Turn
    ) -> AsyncIterator:
        data = []
        response_id, finished, has_usage = "", False, False
        async for line in response.aiter_lines():
            if line.startswith("data:"):
                data.append(line[5:].lstrip())
            elif not line and data:
                payload = json.loads("\n".join(data))
                data.clear()
                if "error" in payload:
                    _record_error_side_effects(
                        payload["error"].get("code", 502), response.headers, payload
                    )
                    raise _error(
                        payload["error"].get("code", 502), response.headers, payload
                    )
                raw = payload.get("response", payload)
                if isinstance(raw.get("responseId"), str) and raw["responseId"]:
                    response_id = raw["responseId"]
                finished |= any(c.get("finishReason") for c in raw.get("candidates", []))
                has_usage |= "usageMetadata" in raw
                yield raw, response
        if data:
            raise CustomLLMError(502, "Antigravity stream ended inside an SSE event")
        if not finished:
            raise CustomLLMError(502, "Antigravity stream ended without a finish reason")
        if turn.key and has_usage:
            await asyncio.to_thread(_finish_turn, turn, response_id)

    async def astreaming(
        self, model: str, messages: list, logging_obj: Any, **kwargs: Any
    ) -> AsyncIterator:
        parser = ModelResponseIterator(
            streaming_response=None, sync_stream=False, logging_obj=logging_obj
        )
        usage, finish = None, "stop"
        async for raw, _ in self._generate(model=model, messages=messages, logging_obj=logging_obj, **kwargs):
            chunk = parser.chunk_parser(raw)
            if chunk is None:
                continue
            chunk.model = model
            if chunk.usage is not None:
                usage = chunk.usage.model_dump(exclude_none=True)
                chunk.usage = None
            for choice in chunk.choices:
                if choice.delta.tool_calls:
                    finish = "tool_calls"
                elif (
                    any(c.get("finishReason") for c in raw.get("candidates", []))
                    and finish != "tool_calls"
                ):
                    finish = choice.finish_reason or "stop"
                # LiteLLM's Gemini parser sets a reason even on intermediate chunks.
                choice.finish_reason = None
            yield chunk
        if usage is None:
            raise CustomLLMError(502, "Antigravity stream ended without final usage")
        # A ModelResponseStream with an empty finish delta loses its usage in
        # CustomStreamWrapper. The generic terminal chunk preserves it in all bridges.
        yield {
            "text": "",
            "tool_use": None,
            "is_finished": True,
            "finish_reason": finish,
            "usage": usage,
            "index": 0,
        }

    async def acompletion(
        self, model: str, messages: list, logging_obj: Any, **kwargs: Any
    ) -> Any:
        combined, candidates = {}, {}
        raw_response = None
        async for raw, raw_response in self._generate(
            model=model, messages=messages, logging_obj=logging_obj, **kwargs
        ):
            combined.update({k: v for k, v in raw.items() if k != "candidates"})
            for candidate in raw.get("candidates", []):
                target = candidates.setdefault(
                    candidate.get("index", 0),
                    {"content": {"role": "model", "parts": []}},
                )
                target["content"]["parts"].extend(
                    candidate.get("content", {}).get("parts", [])
                )
                target.update({k: v for k, v in candidate.items() if k != "content"})
        if raw_response is None or "usageMetadata" not in combined:
            raise CustomLLMError(502, "Antigravity stream ended without final usage")
        combined["candidates"] = list(candidates.values())
        # Transform only after real usage is known; stream_chunk_builder would
        # otherwise cache an estimated response_cost before usage is overwritten.
        response = VertexGeminiConfig().transform_google_generate_content_to_openai_model_response(
            completion_response=combined,
            model_response=ModelResponse(),
            model=model,
            logging_obj=logging_obj,
            raw_response=raw_response,
        )
        response.model = model
        return response

    def completion(self, **kwargs: Any) -> Any:
        return asyncio.run(self.acompletion(**kwargs))

    def streaming(self, **kwargs: Any) -> Iterator:
        loop = asyncio.new_event_loop()
        stream = self.astreaming(**kwargs)
        try:
            while True:
                try:
                    yield loop.run_until_complete(anext(stream))
                except StopAsyncIteration:
                    return
        finally:
            loop.run_until_complete(stream.aclose())
            loop.run_until_complete(loop.shutdown_asyncgens())
            loop.close()


handler = AntigravityProvider()

if __name__ == "__main__":
    args = sys.argv[1:]
    if args not in (["login"], ["login", "--start"], ["login", "--finish"]):
        raise SystemExit(
            "Usage: python antigravity_provider.py login [--start | --finish]"
        )
    if args != ["login", "--finish"]:
        _start_login()
    if args != ["login", "--start"]:
        _finish_login()
