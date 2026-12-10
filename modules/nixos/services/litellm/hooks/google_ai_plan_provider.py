"""Gemini on the Google AI Ultra plan with the operator's approved desktop OAuth client.

Protocol reference: earendil-works/pi#12614 (628d2cc), api/google-interactions.ts,
api/google-interactions-errors.ts and auth/oauth/google-ai-plan.ts (MIT).
Run this file with `login` inside the LiteLLM Python environment to connect.
"""

from __future__ import annotations

import asyncio
import base64
import email.utils
import fcntl
import hashlib
import json
import os
import re
import secrets
import stat
import sys
import tempfile
import time
import urllib.parse
from collections.abc import AsyncIterator, Iterator
from contextlib import contextmanager
from pathlib import Path
from typing import Any

import httpx
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric import ec
from cryptography.hazmat.primitives.asymmetric.utils import decode_dss_signature
from litellm import Choices, CustomLLM, Message, ModelResponse, Usage
from litellm.litellm_core_utils.prompt_templates.factory import (
    THOUGHT_SIGNATURE_SEPARATOR,
    get_thought_signature_from_tool,
)
from litellm.litellm_core_utils.prompt_templates.image_handling import (
    async_inline_remote_media,
)
from litellm.llms.custom_llm import CustomLLMError
from litellm.types.utils import (
    ChatCompletionDeltaToolCall,
    Delta,
    Function,
    ModelResponseStream,
    StreamingChoices,
)

ENDPOINT = (
    "https://generativelanguage.googleapis.com/v1beta/interactions:createPerUserQuota"
)
AUTHORIZE_URL = "https://accounts.google.com/o/oauth2/v2/auth"
TOKEN_URL = "https://oauth2.googleapis.com/token"
QUOTA_SCOPE = "https://www.googleapis.com/auth/generative-language.peruserquota"
SCOPES = f"openid email profile {QUOTA_SCOPE}"
DEFAULT_USER_AGENT = "LiteLLM"
CALLBACK_PATH = "/oauth2callback"
SKIP_THOUGHT_SIGNATURE = "skip_thought_signature_validator"
# Reasoning efforts from least to most thinking, "none" being LiteLLM's "off".
EFFORTS = ("none", "minimal", "low", "medium", "high", "xhigh", "max")
SIGN_IN_AGAIN = "Sign in again: run google_ai_plan_provider.py login."
# Interactions error codes on the SSE `error` event, as HTTP statuses.
ERROR_STATUS = {
    "INVALID_ARGUMENT": 400,
    "UNAUTHENTICATED": 401,
    "PERMISSION_DENIED": 403,
    "NOT_FOUND": 404,
    "RESOURCE_EXHAUSTED": 429,
    "UNAVAILABLE": 503,
    "DEADLINE_EXCEEDED": 504,
}


def _b64url(data: bytes) -> str:
    return base64.urlsafe_b64encode(data).decode().rstrip("=")


def _b64url_int(value: int) -> str:
    return _b64url(value.to_bytes(32, "big"))


def _compact(value: Any) -> bytes:
    return json.dumps(value, separators=(",", ":")).encode()


def _credential_path() -> Path:
    directory = os.environ.get("GOOGLE_AI_PLAN_TOKEN_DIR")
    if directory is not None and not directory.strip():
        raise CustomLLMError(500, "GOOGLE_AI_PLAN_TOKEN_DIR must not be empty")
    root = Path(directory) if directory else Path.home() / ".config/google-ai-plan"
    return root / "credentials.json"


def _client() -> dict[str, str]:
    client = {}
    for field in ("client_id", "client_secret"):
        name = f"GOOGLE_AI_PLAN_OAUTH_{field.upper()}"
        value = os.environ.get(name, "").strip()
        if not value:
            raise CustomLLMError(
                500, f"Google AI Ultra plan OAuth client requires {name}"
            )
        client[field] = value
    return client


def _user_agent() -> str:
    return os.environ.get("GOOGLE_AI_PLAN_USER_AGENT", "").strip() or DEFAULT_USER_AGENT


def _check_client(record: dict, client: dict[str, str]) -> None:
    if record.get("client_id") != client["client_id"]:
        raise CustomLLMError(
            401, f"Google sign-in does not match the configured OAuth client. {SIGN_IN_AGAIN}"
        )


@contextmanager
def _locked(directory: Path) -> Iterator[None]:
    fd = os.open(directory / ".lock", os.O_CREAT | os.O_RDWR, 0o600)
    with os.fdopen(fd, "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        yield


def _save(path: Path, value: dict) -> None:
    fd, name = tempfile.mkstemp(prefix=".credentials-", dir=path.parent)
    try:
        with os.fdopen(fd, "w") as stream:
            json.dump(value, stream)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(name, path)
    finally:
        if os.path.exists(name):
            os.unlink(name)


def _read_private(path: Path) -> dict:
    if stat.S_IMODE(path.stat().st_mode) & 0o077:
        raise CustomLLMError(401, f"{path.name} must have mode 0600")
    return json.loads(path.read_text())


def _new_dpop_key() -> dict[str, str]:
    """A P-256 key as a JWK; Google binds the refresh token to it."""
    key = ec.generate_private_key(ec.SECP256R1())
    numbers = key.private_numbers()
    return {
        "kty": "EC",
        "crv": "P-256",
        "x": _b64url_int(numbers.public_numbers.x),
        "y": _b64url_int(numbers.public_numbers.y),
        "d": _b64url_int(numbers.private_value),
    }


def _dpop_proof(
    key: dict[str, str], jti: str, nonce: str | None = None, iat: int | None = None
) -> str:
    """DPoP proof (RFC 9449) for the token endpoint, signed as raw R||S like WebCrypto."""
    header = {
        "typ": "dpop+jwt",
        "alg": "ES256",
        "jwk": {name: key[name] for name in ("kty", "crv", "x", "y")},
    }
    payload = {
        "jti": jti,
        **({"nonce": nonce} if nonce else {}),
        "htm": "POST",
        "htu": TOKEN_URL,
        "iat": int(time.time()) if iat is None else iat,
    }
    signing_input = f"{_b64url(_compact(header))}.{_b64url(_compact(payload))}"
    d = int.from_bytes(
        base64.urlsafe_b64decode(key["d"] + "=" * (-len(key["d"]) % 4)), "big"
    )
    der = ec.derive_private_key(d, ec.SECP256R1()).sign(
        signing_input.encode(), ec.ECDSA(hashes.SHA256())
    )
    r, s = decode_dss_signature(der)
    return f"{signing_input}.{_b64url(r.to_bytes(32, 'big') + s.to_bytes(32, 'big'))}"


def _post_token(
    params: dict[str, str], proof: str
) -> tuple[int, dict, str | None, int | None]:
    with httpx.Client(timeout=30) as client:
        response = client.post(
            TOKEN_URL,
            data=params,
            headers={
                "Accept": "application/json",
                "DPoP": proof,
                "User-Agent": _user_agent(),
            },
        )
    try:
        body = response.json()
    except ValueError:
        body = {
            "error": f"HTTP {response.status_code}",
            "error_description": response.text,
        }
    try:
        date = email.utils.parsedate_to_datetime(response.headers["date"])
        server_time = int(date.timestamp())
    except (KeyError, ValueError, TypeError, OverflowError):
        server_time = None
    return response.status_code, body, response.headers.get("dpop-nonce"), server_time


def _token_error(prefix: str, status: int, body: dict) -> CustomLLMError:
    detail = f"{body.get('error', '')} {body.get('error_description', '')}".strip()
    return CustomLLMError(
        status if status >= 400 else 502, f"{prefix}: {status} {detail}"
    )


def _token_fields(body: dict) -> dict:
    now = time.time()
    access = body.get("access_token")
    lifetime = body.get("expires_in")
    if (
        not isinstance(access, str)
        or not access.strip()
        or type(lifetime) is not int
        or lifetime <= 0
    ):
        raise CustomLLMError(
            502, "Google token response has no usable access_token or expires_in"
        )
    fields = {"access_token": access, "expires_at": now + lifetime}
    if "refresh_token_expires_in" in body:
        duration = body["refresh_token_expires_in"]
        if type(duration) is not int or duration < 0:
            raise CustomLLMError(502, "Invalid Google refresh_token_expires_in")
        fields["refresh_expires_at"] = now + duration
    refresh = body.get("refresh_token")
    if isinstance(refresh, str) and refresh.strip():
        fields["refresh_token"] = refresh
    return fields


def _refresh(credentials: dict, client: dict[str, str]) -> dict:
    nonce, iat = credentials.get("dpop_nonce"), None
    for attempt in range(2):
        status, body, new_nonce, server_time = _post_token(
            {
                **client,
                "grant_type": "refresh_token",
                "refresh_token": credentials["refresh_token"],
            },
            _dpop_proof(
                credentials["dpop_key"], _b64url(secrets.token_bytes(24)), nonce, iat
            ),
        )
        if attempt or status != 400:
            break
        if body.get("error") == "use_dpop_nonce" and new_nonce:
            nonce = new_nonce
        elif body.get("error") == "invalid_dpop_proof" and server_time is not None:
            iat = server_time
        else:
            break
    if status != 200 or body.get("error"):
        # Final per Google: the grant expired or was revoked, or the client lost access.
        if body.get("error") in ("invalid_grant", "unauthorized_client"):
            raise CustomLLMError(
                401, f"Google token refresh rejected ({body['error']}). {SIGN_IN_AGAIN}"
            )
        raise _token_error("Google token refresh failed", status, body)
    if "scope" in body and QUOTA_SCOPE not in (body["scope"] or "").split():
        raise CustomLLMError(
            401, f"Google sign-in no longer grants the Gemini permission. {SIGN_IN_AGAIN}"
        )
    return {
        **credentials,
        **_token_fields(body),
        "dpop_nonce": new_nonce or nonce,
    }


def _check_grant_expiry(credentials: dict) -> None:
    expiry = credentials.get("refresh_expires_at")
    if expiry is not None and expiry <= time.time():
        raise CustomLLMError(401, f"Google AI Ultra plan grant has expired. {SIGN_IN_AGAIN}")


def _credentials() -> dict:
    client = _client()
    path = _credential_path()
    if not path.exists():
        raise CustomLLMError(
            401,
            "Google AI Ultra plan is not connected; run google_ai_plan_provider.py login",
        )
    # Serialize read/refresh/replace across workers: refreshes rotate the DPoP nonce.
    with _locked(path.parent):
        credentials = _read_private(path)
        _check_client(credentials, client)
        _check_grant_expiry(credentials)
        if credentials["expires_at"] <= time.time() + 300:
            credentials = _refresh(credentials, client)
            _save(path, credentials)
            _check_grant_expiry(credentials)
        return credentials


def _id_token_claims(id_token: str | None, nonce: str, client_id: str) -> dict:
    if not id_token:
        raise ValueError("Google sign-in returned no ID token")
    # Straight from Google's token endpoint over TLS, so the claims are read without
    # verifying the signature (OpenID Connect Core 3.1.3.7).
    payload = id_token.split(".")[1]
    claims = json.loads(base64.urlsafe_b64decode(payload + "=" * (-len(payload) % 4)))
    if (
        claims.get("iss") not in ("https://accounts.google.com", "accounts.google.com")
        or claims.get("aud") != client_id
        or not isinstance(claims.get("sub"), str)
        or not claims["sub"].strip()
        or claims.get("nonce") != nonce
        or type(claims.get("exp")) not in (int, float)
        or claims["exp"] <= time.time() - 60
    ):
        raise ValueError("Google sign-in returned an ID token that failed validation")
    return claims


def _start_login() -> None:
    client = _client()
    verifier = secrets.token_urlsafe(48)
    state = _b64url(secrets.token_bytes(32))
    nonce = _b64url(secrets.token_bytes(32))
    # Desktop app clients accept any loopback port. Nothing listens there: the
    # browser's final URL is pasted back instead.
    redirect_uri = f"http://127.0.0.1:{49152 + secrets.randbelow(16384)}{CALLBACK_PATH}"
    path = _credential_path().parent / ".oauth.json"
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with _locked(path.parent):
        _save(
            path,
            {
                "client_id": client["client_id"],
                "state": state,
                "verifier": verifier,
                "nonce": nonce,
                "redirect_uri": redirect_uri,
                "dpop_key": _new_dpop_key(),
            },
        )
    params = {
        "client_id": client["client_id"],
        "redirect_uri": redirect_uri,
        "response_type": "code",
        "scope": SCOPES,
        "code_challenge": _b64url(hashlib.sha256(verifier.encode()).digest()),
        "code_challenge_method": "S256",
        "state": state,
        "nonce": nonce,
    }
    print(
        "Open this URL, continue with Google, then paste the final URL from the "
        "browser's address bar (the page itself will not load):",
        flush=True,
    )
    print(
        f"{AUTHORIZE_URL}?{urllib.parse.urlencode(params, quote_via=urllib.parse.quote)}",
        flush=True,
    )


def _consume_login(
    path: Path, client: dict[str, str], final_url: str
) -> tuple[dict, str]:
    callback = urllib.parse.urlsplit(final_url)
    query = urllib.parse.parse_qs(callback.query)
    with _locked(path.parent):
        pending = _read_private(path)
        _check_client(pending, client)
        if callback._replace(query="", fragment="").geturl() != pending["redirect_uri"]:
            raise ValueError("Sign-in redirect URI mismatch")
        if not secrets.compare_digest(query.get("state", [""])[0], pending["state"]):
            raise ValueError("Sign-in state mismatch")
        error = query.get("error", [""])[0]
        if error == "access_denied":
            raise ValueError("Sign-in was canceled")
        if error:
            raise ValueError(f"Google sign-in failed: {error}")
        code = query.get("code", [""])[0]
        if not code:
            raise ValueError("Missing authorization code")
        # A transport failure can mean Google already consumed the code.
        path.unlink()
    return pending, code


def _finish_login() -> None:
    client = _client()
    path = _credential_path()
    pending_path = path.parent / ".oauth.json"
    pending, code = _consume_login(pending_path, client, input("Final URL: ").strip())
    # The exchange proof uses the code's hash as jti; a random jti burns the single-use code.
    status, body, nonce, _ = _post_token(
        {
            **client,
            "grant_type": "authorization_code",
            "code": code,
            "code_verifier": pending["verifier"],
            "redirect_uri": pending["redirect_uri"],
        },
        _dpop_proof(
            pending["dpop_key"], _b64url(hashlib.sha256(code.encode()).digest())
        ),
    )
    if status != 200 or body.get("error"):
        raise _token_error("Google sign-in failed", status, body)
    if QUOTA_SCOPE not in body.get("scope", "").split():
        raise ValueError(
            "Google did not grant access to the Google AI Ultra plan; sign in again"
        )
    claims = _id_token_claims(
        body.get("id_token"), pending["nonce"], client["client_id"]
    )
    credentials = {
        **_token_fields(body),
        "client_id": client["client_id"],
        "dpop_nonce": nonce,
        "dpop_key": pending["dpop_key"],
    }
    if "refresh_token" not in credentials:
        raise ValueError("Google sign-in returned no refresh token")
    _check_grant_expiry(credentials)
    with _locked(path.parent):
        _save(path, credentials)
    print(
        f"Connected as {claims.get('email', 'unknown')}; credentials saved to {path}."
    )


def _thinking_level(effort: Any, levels: list[str]) -> str | None:
    """Clamp to the nearest supported level, preferring more thinking."""
    if isinstance(effort, dict):
        effort = effort.get("effort")
    if effort is None:
        return None
    effort = "none" if effort == "disable" else effort
    if effort in levels:
        return effort
    if effort not in EFFORTS:
        return levels[0]
    index = EFFORTS.index(effort)
    for level in (*EFFORTS[index:], *reversed(EFFORTS[:index])):
        if level in levels:
            return level
    return levels[0]


def _text(content: Any) -> str:
    if isinstance(content, str):
        return content
    return "".join(
        part.get("text", "") for part in content or [] if part.get("type") == "text"
    )


def _data_part(url: str) -> dict:
    match = re.fullmatch(r"data:([^;,]+)(?:;[^,]*)?;base64,(.*)", url, re.S)
    if not match:
        raise CustomLLMError(
            400, "Google AI Ultra plan media must be data or http(s) URLs"
        )
    mime, data = match.groups()
    kind = next(
        (kind for kind in ("image", "audio", "video") if mime.startswith(f"{kind}/")),
        "document",
    )
    return {"type": kind, "mime_type": mime, "data": data}


def _part(part: dict) -> dict:
    kind = part.get("type")
    if kind == "text":
        return {"type": "text", "text": part["text"]}
    if kind == "image_url":
        url = part["image_url"]
        return _data_part(url["url"] if isinstance(url, dict) else url)
    if kind == "file" and (part.get("file") or {}).get("file_data"):
        return _data_part(part["file"]["file_data"])
    raise CustomLLMError(400, f"Google AI Ultra plan does not support {kind} content")


def _call_id(tool_call_id: str) -> str:
    return tool_call_id.split(THOUGHT_SIGNATURE_SEPARATOR, 1)[0]


def _steps(messages: list) -> tuple[list[str], list[dict]]:
    """OpenAI messages as Interactions steps, plus the system instruction parts."""
    system, steps, names = [], [], {}
    for message in messages:
        role, content = message["role"], message.get("content")
        if role in ("system", "developer"):
            system.append(_text(content))
        elif role == "user":
            parts = (
                [{"type": "text", "text": content}]
                if isinstance(content, str)
                else [_part(part) for part in content or []]
            )
            if parts:
                steps.append({"type": "user_input", "content": parts})
        elif role == "assistant":
            calls = message.get("tool_calls") or []
            # A call's id carries the signature of the thought step before it.
            signatures = [get_thought_signature_from_tool(call) for call in calls]
            summary = message.get("reasoning_content")
            if signatures and signatures[0]:
                steps.append(
                    {
                        "type": "thought",
                        "signature": signatures[0],
                        **(
                            {"summary": [{"type": "text", "text": summary}]}
                            if summary
                            else {}
                        ),
                    }
                )
            text = _text(content)
            if text:
                steps.append(
                    {
                        "type": "model_output",
                        "content": [{"type": "text", "text": text}],
                    }
                )
            for index, (call, signature) in enumerate(
                zip(calls, signatures, strict=True)
            ):
                if index > 0 and signature:
                    steps.append({"type": "thought", "signature": signature})
                elif index == 0 and not signature:
                    # Gemini rejects function calls without a signed thought before
                    # them, e.g. from another model; Google's sentinel skips the check.
                    steps.append(
                        {"type": "thought", "signature": SKIP_THOUGHT_SIGNATURE}
                    )
                call_id = _call_id(call["id"])
                names[call_id] = call["function"]["name"]
                try:
                    arguments = json.loads(call["function"].get("arguments") or "{}")
                except json.JSONDecodeError as error:
                    raise CustomLLMError(
                        400, f"Tool call {call_id} has invalid JSON arguments: {error}"
                    ) from None
                steps.append(
                    {
                        "type": "function_call",
                        "id": call_id,
                        "name": call["function"]["name"],
                        "arguments": arguments,
                    }
                )
        elif role == "tool":
            call_id = _call_id(message["tool_call_id"])
            if isinstance(content, str):
                result: Any = content
            else:
                parts = [_part(part) for part in content or []]
                result = (
                    parts
                    if any(part["type"] != "text" for part in parts)
                    else "\n".join(part["text"] for part in parts)
                )
            name = names.get(call_id) or message.get("name")
            steps.append(
                {
                    "type": "function_result",
                    "call_id": call_id,
                    **({"name": name} if name else {}),
                    "result": result,
                }
            )
        else:
            raise CustomLLMError(
                400, f"Google AI Ultra plan does not support {role} messages"
            )
    return system, steps


def _tools(tools: list | None) -> list[dict]:
    result = []
    for tool in tools or []:
        if tool.get("type") != "function":
            raise CustomLLMError(
                400, f"Google AI Ultra plan does not support {tool.get('type')} tools"
            )
        function = tool["function"]
        result.append(
            {
                "type": "function",
                "name": function["name"],
                **(
                    {"description": function["description"]}
                    if function.get("description")
                    else {}
                ),
                "parameters": function.get("parameters")
                or {"type": "object", "properties": {}},
            }
        )
    return result


def _error(
    status: int, headers: httpx.Headers, body: str | dict, model: str
) -> CustomLLMError:
    """Preserve Google's reason and message; add guidance only on specific evidence."""
    reason, per_day, per_day_limit = None, False, None
    message = body.strip() if isinstance(body, str) else "Google stream error"
    try:
        if isinstance(body, str):
            text = (
                message
                if message.startswith(("[", "{"))
                else next(
                    (line[5:].strip() for line in message.splitlines() if line.startswith("data:")),
                    "",
                )
            )
            parsed = json.loads(text)
            error = (parsed[0] if isinstance(parsed, list) else parsed)["error"]
        else:
            error = body
        message = error.get("message") or message
        reason = error.get("reason") or error.get("status")
        for detail in error.get("details") or []:
            kind = str(detail.get("@type"))
            if kind.endswith("google.rpc.ErrorInfo"):
                reason = detail.get("reason") or reason
            elif kind.endswith("google.rpc.QuotaFailure"):
                for violation in detail.get("violations") or []:
                    if "PerDay" in str(violation.get("quotaId")):
                        per_day = True
                        value = violation.get("quotaValue")
                        per_day_limit = (
                            int(value) if str(value).strip().isdigit() else None
                        )
    except (ValueError, KeyError, IndexError, TypeError, AttributeError):
        pass

    hint = None
    not_on_plan = f"{model} is not available on the Google AI Ultra plan."
    if status == 429:
        daily = re.search(r"reached today's .*? limit", message, re.I)
        per_day_message = re.search(
            r"rate limit exceeded(?: for model \S+)? \(limit: (\d+) (?:tokens|requests) per day\)",
            message,
            re.I,
        )
        if per_day_limit == 0 or (per_day_message and per_day_message[1] == "0"):
            hint = not_on_plan
        elif daily or per_day_message or per_day:
            reset = ""
            seconds = headers.get("retry-after", "")
            if not daily and seconds.isdigit() and int(seconds) > 0:
                hours, minutes = divmod(-(-int(seconds) // 60), 60)
                reset = f" (resets in {f'{hours}h ' if hours else ''}{minutes}m)"
            hint = f"Daily limit reached for {model}{reset}."
    elif status == 400 and re.search(
        r"not supported for per-user quota", message, re.I
    ):
        hint = not_on_plan
    elif status == 401 or (
        status == 403
        and (
            reason == "ACCESS_TOKEN_SCOPE_INSUFFICIENT"
            or re.search(r"insufficient authentication scopes", message, re.I)
        )
    ):
        hint = SIGN_IN_AGAIN
    elif status == 403 and re.search(r"oauth client is not authorized", message, re.I):
        hint = "Check approval for the configured OAuth client."
    if reason:
        message = f"{reason}: {message}"
    return CustomLLMError(status, " ".join(filter(None, [message, hint])))


def _usage(usage: dict) -> Usage:
    cached = usage.get("total_cached_tokens", 0)
    thought = usage.get("total_thought_tokens", 0)
    prompt = usage.get("total_input_tokens", 0)
    completion = usage.get("total_output_tokens", 0) + thought
    return Usage(
        prompt_tokens=prompt,
        completion_tokens=completion,
        total_tokens=usage.get("total_tokens", prompt + completion),
        prompt_tokens_details={"cached_tokens": cached},
        completion_tokens_details={"reasoning_tokens": thought},
    )


class _Turn:
    """Interactions step events as ("reasoning" | "text" | "call" | "arguments" | "done", ...)."""

    def __init__(self) -> None:
        self.steps: dict[int, dict] = {}
        self.calls = 0
        # Signature of the latest thought step, for the function call after it.
        self.signature = ""
        self.finish: str | None = None

    def handle(self, event: dict) -> Iterator[tuple]:
        kind = event.get("event_type")
        if kind == "step.start":
            step = event["step"]
            state = {"type": step.get("type")}
            self.steps[event["index"]] = state
            if state["type"] == "thought":
                self.signature = step.get("signature") or ""
            elif state["type"] == "function_call":
                call_id = step["id"]
                if self.signature:
                    call_id = f"{call_id}{THOUGHT_SIGNATURE_SEPARATOR}{self.signature}"
                    self.signature = ""
                state.update(
                    call=self.calls, arguments=step.get("arguments"), streamed=False
                )
                self.calls += 1
                yield ("call", state["call"], call_id, step["name"])
        elif kind == "step.delta":
            state = self.steps.get(event["index"], {})
            delta = event["delta"]
            if delta.get("type") == "text" and state.get("type") == "model_output":
                yield ("text", delta.get("text", ""))
            elif (
                delta.get("type") == "thought_summary"
                and state.get("type") == "thought"
            ):
                content = delta.get("content") or {}
                if content.get("type") == "text" and content.get("text"):
                    yield ("reasoning", content["text"])
            elif (
                delta.get("type") == "thought_signature"
                and state.get("type") == "thought"
            ):
                self.signature += delta.get("signature") or ""
            elif (
                delta.get("type") == "arguments_delta"
                and state.get("type") == "function_call"
            ):
                if delta.get("arguments"):
                    state["streamed"] = True
                    yield ("arguments", state["call"], delta["arguments"])
        elif kind == "step.stop":
            state = self.steps.pop(event["index"], {})
            # Arguments may arrive whole on step.start instead of as deltas.
            if state.get("type") == "function_call" and not state["streamed"]:
                yield ("arguments", state["call"], json.dumps(state["arguments"] or {}))
        elif kind == "interaction.completed":
            interaction = event["interaction"]
            status = interaction.get("status")
            self.finish = {
                "completed": "stop",
                "requires_action": "tool_calls",
                "incomplete": "length",
            }.get(status)
            if self.finish is None:
                raise CustomLLMError(
                    502, f"Google interaction ended with status {status}"
                )
            usage = interaction.get("usage")
            yield ("done", self.finish, _usage(usage) if usage else None)


class GoogleAiPlanProvider(CustomLLM):
    async def _request(
        self, model: str, messages: list, optional_params: dict, litellm_params: dict
    ) -> tuple[dict, dict]:
        credentials = await asyncio.to_thread(_credentials)
        info = litellm_params.get("model_info") or (
            (litellm_params.get("metadata") or {}).get("model_info") or {}
        )
        levels = info.get("reasoning_effort_levels")
        if not levels:
            raise CustomLLMError(
                400,
                "Google AI Ultra plan deployment is missing model_info.reasoning_effort_levels",
            )
        if optional_params.get("n") not in (None, 1):
            raise CustomLLMError(
                400, "Google AI Ultra plan supports one choice per request"
            )

        # Remote media is inlined: the plan endpoint takes data, not URLs.
        system, steps = _steps(await async_inline_remote_media(messages))
        tools = _tools(optional_params.get("tools"))
        generation: dict[str, Any] = {}
        level = _thinking_level(optional_params.get("reasoning_effort"), levels)
        if level:
            generation.update(thinking_level=level, thinking_summaries="auto")
        max_tokens = optional_params.get(
            "max_completion_tokens"
        ) or optional_params.get("max_tokens")
        if max_tokens:
            generation["max_output_tokens"] = max_tokens
        choice = optional_params.get("tool_choice")
        if tools and choice:
            generation["tool_choice"] = (
                {
                    "allowed_tools": {
                        "mode": "any",
                        "tools": [choice["function"]["name"]],
                    }
                }
                if isinstance(choice, dict)
                else {"required": "any"}.get(choice, choice)
            )
        stop = optional_params.get("stop")
        if stop:
            generation["stop_sequences"] = [stop] if isinstance(stop, str) else stop
        if optional_params.get("seed") is not None:
            generation["seed"] = optional_params["seed"]
        # The Interactions API has no sampling settings.

        payload: dict[str, Any] = {"model": model, "store": False, "stream": True}
        if any(system):
            payload["system_instruction"] = "\n\n".join(part for part in system if part)
        if tools:
            payload["tools"] = tools
        response_format = optional_params.get("response_format") or {}
        if response_format.get("type") in ("json_object", "json_schema"):
            schema = (response_format.get("json_schema") or {}).get("schema")
            payload["response_format"] = {
                "type": "text",
                "mime_type": "application/json",
                **({"schema": schema} if schema else {}),
            }
        if generation:
            payload["generation_config"] = generation
        payload["input"] = steps
        return credentials, payload

    async def _events(
        self,
        model: str,
        messages: list,
        optional_params: dict,
        litellm_params: dict,
        timeout: Any = None,
        **kwargs: Any,
    ) -> AsyncIterator[tuple]:
        credentials, payload = await self._request(
            model, messages, optional_params, litellm_params
        )
        turn = _Turn()
        async with httpx.AsyncClient(timeout=timeout or 600) as client:
            async with client.stream(
                "POST",
                ENDPOINT,
                json=payload,
                headers={
                    "Authorization": f"Bearer {credentials['access_token']}",
                    "User-Agent": _user_agent(),
                    "accept": "text/event-stream",
                    "content-type": "application/json",
                },
            ) as response:
                if response.is_error:
                    body = (await response.aread()).decode(errors="replace")
                    raise _error(response.status_code, response.headers, body, model)
                data: list[str] = []
                lines = response.aiter_lines()
                while turn.finish is None:
                    line = await anext(lines, None)
                    if line is not None and line.startswith("data:"):
                        data.append(line[5:].lstrip())
                    elif not line and data:
                        text = "\n".join(data)
                        data.clear()
                        # Google sends `[DONE]` after interaction.completed.
                        if text != "[DONE]":
                            event = json.loads(text)
                            if event.get("event_type") == "error":
                                error = event.get("error") or {}
                                code = error.get("status") or error.get("code")
                                status = (
                                    code if type(code) is int else ERROR_STATUS.get(code, 502)
                                )
                                raise _error(status, response.headers, error, model)
                            for item in turn.handle(event):
                                yield item
                    if line is None:
                        break
        if turn.finish is None:
            # A stream that closes early is an interrupted turn, not a short answer.
            raise CustomLLMError(
                502, "Google stream ended before interaction.completed"
            )

    async def astreaming(
        self, model: str, messages: list, logging_obj: Any, **kwargs: Any
    ) -> AsyncIterator:
        async for event in self._events(model=model, messages=messages, **kwargs):
            kind = event[0]
            if kind == "done":
                _, finish, usage = event
                # A ModelResponseStream with an empty finish delta loses its usage in
                # CustomStreamWrapper. The generic terminal chunk preserves it.
                yield {
                    "text": "",
                    "tool_use": None,
                    "is_finished": True,
                    "finish_reason": finish,
                    "usage": usage.model_dump(exclude_none=True) if usage else None,
                    "index": 0,
                }
                continue
            if kind == "reasoning":
                delta = Delta(reasoning_content=event[1])
            elif kind == "text":
                delta = Delta(content=event[1])
            elif kind == "call":
                _, index, call_id, name = event
                delta = Delta(
                    tool_calls=[
                        ChatCompletionDeltaToolCall(
                            index=index,
                            id=call_id,
                            type="function",
                            function=Function(name=name, arguments=""),
                        )
                    ]
                )
            else:
                _, index, arguments = event
                delta = Delta(
                    tool_calls=[
                        ChatCompletionDeltaToolCall(
                            index=index, function=Function(arguments=arguments)
                        )
                    ]
                )
            yield ModelResponseStream(
                model=model, choices=[StreamingChoices(index=0, delta=delta)]
            )

    async def acompletion(
        self, model: str, messages: list, logging_obj: Any, **kwargs: Any
    ) -> Any:
        reasoning, text, calls = [], [], []
        finish, usage = "stop", None
        async for event in self._events(model=model, messages=messages, **kwargs):
            kind = event[0]
            if kind == "reasoning":
                reasoning.append(event[1])
            elif kind == "text":
                text.append(event[1])
            elif kind == "call":
                calls.append(
                    {
                        "id": event[2],
                        "type": "function",
                        "function": {"name": event[3], "arguments": ""},
                    }
                )
            elif kind == "arguments":
                calls[event[1]]["function"]["arguments"] += event[2]
            else:
                _, finish, usage = event
        response = ModelResponse(
            model=model,
            choices=[
                Choices(
                    index=0,
                    finish_reason=finish,
                    message=Message(
                        content="".join(text) or None,
                        reasoning_content="".join(reasoning) or None,
                        tool_calls=calls or None,
                    ),
                )
            ],
        )
        if usage is not None:
            response.usage = usage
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


handler = GoogleAiPlanProvider()

if __name__ == "__main__":
    args = sys.argv[1:]
    if args not in (["login"], ["login", "--start"], ["login", "--finish"]):
        raise SystemExit(
            "Usage: python google_ai_plan_provider.py login [--start | --finish]"
        )
    if args != ["login", "--finish"]:
        _start_login()
    if args != ["login", "--start"]:
        _finish_login()
