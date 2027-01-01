"""Offline tests for the Antigravity hook's P0 hardening.

Run with the proxy's Python/LiteLLM environment. No network: httpx
transports are mocked and the socket layer refuses connections.
"""

import asyncio
import io
import json
import os
import socket
import stat
import sys
import tempfile
import time
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest.mock import patch

HOOKS = Path(__file__).resolve().parents[2] / "modules/nixos/services/litellm/hooks"
TOKEN_URL = "https://oauth2.googleapis.com/token"
ENDPOINT = "https://daily-cloudcode-pa.googleapis.com"
APPEAL_URL = "https://antigravity.example/appeal"
VALIDATION_URL = "https://antigravity.example/validate"


def _terminal_403():
    return {
        "error": {
            "code": 403,
            "status": "PERMISSION_DENIED",
            "message": (
                "This service has been disabled in this account for "
                "violation of Terms of Service."
            ),
            "details": [
                {
                    "@type": "type.googleapis.com/google.rpc.ErrorInfo",
                    "reason": "TOS_VIOLATION",
                    "domain": "antigravity.googleapis.com",
                    "metadata": {
                        "appeal_url": APPEAL_URL,
                        "validation_url": VALIDATION_URL,
                    },
                }
            ],
        }
    }


def _bare_429():
    return {
        "error": {
            "code": 429,
            "status": "RESOURCE_EXHAUSTED",
            "message": "Quota exceeded",
        }
    }


def _token_payload(access="offline-access"):
    return {
        "access_token": access,
        "refresh_token": "offline-refresh",
        "expires_in": 3600,
    }


class AntigravityHardeningTest(unittest.TestCase):
    def setUp(self):
        for name in ("connect", "connect_ex", "sendto"):
            self.enterContext(
                patch.object(socket.socket, name, side_effect=AssertionError("offline"))
            )
        self.enterContext(
            patch.object(socket, "getaddrinfo", side_effect=AssertionError("offline"))
        )
        home = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.tokens = home / "tokens"
        self.enterContext(
            patch.dict(
                os.environ,
                {
                    "HOME": str(home),
                    "LITELLM_LOCAL_MODEL_COST_MAP": "True",
                    "LITELLM_LOG": "ERROR",
                    "ANTIGRAVITY_TOKEN_DIR": str(self.tokens),
                    "ANTIGRAVITY_OAUTH_CLIENT_ID": "offline-client.invalid",
                    "ANTIGRAVITY_OAUTH_CLIENT_SECRET": "synthetic-offline-secret",
                    "ANTIGRAVITY_USER_AGENT": "antigravity/cli/test",
                    "REDIS_URL": "redis://127.0.0.1:6379/0",
                },
                clear=True,
            )
        )
        self.enterContext(patch.object(sys, "path", [str(HOOKS), *sys.path]))
        import antigravity_provider
        import httpx

        self.hook = antigravity_provider
        self.http = httpx
        self.requests = []
        transport = httpx.MockTransport(self.respond)
        self.enterContext(
            patch.object(httpx.HTTPTransport, "handle_request", transport.handle_request)
        )
        self.enterContext(
            patch.object(
                httpx.AsyncHTTPTransport,
                "handle_async_request",
                transport.handle_async_request,
            )
        )
        self.tokens.mkdir(mode=0o700)
        self.save_credentials(expires_at=time.time() + 3600)

    def save_credentials(self, expires_at):
        path = self.tokens / "credentials.json"
        path.write_text(
            json.dumps(
                {
                    "refresh_token": "offline-refresh",
                    "access_token": "offline-access",
                    "expires_at": expires_at,
                    "project": "offline-project",
                    "catalog": {
                        "models": {
                            "gemini-4-carbon-high": {
                                "model": "gemini-4-carbon-high",
                                "thinkingLevel": 3,
                                "maxOutputTokens": 100,
                            }
                        },
                        "groups": {"gemini-4-carbon": ["low", "high"]},
                        "default": "gemini-4-carbon-high",
                        "fetched_at": time.time(),
                    },
                }
            )
        )
        path.chmod(0o600)

    def respond(self, request):
        self.requests.append(request)
        if str(request.url) == TOKEN_URL:
            return self.http.Response(200, json=_token_payload())
        if ":loadCodeAssist" in str(request.url):
            return self.http.Response(
                200,
                json={
                    "cloudaicompanionProject": "offline-project",
                    "currentTier": {"id": "standard-tier"},
                    "paidTier": {"id": "standard-tier"},
                },
            )
        if ":fetchAvailableModels" in str(request.url):
            return self.http.Response(
                200,
                json={
                    "models": {
                        "gemini-4-carbon-high": {
                            "model": "gemini-4-carbon-high",
                            "thinkingLevel": 3,
                            "maxOutputTokens": 100,
                        }
                    },
                    "groupedModels": {
                        "gemini-4-carbon": {
                            "supportedThinkingLevels": [
                                {"thinkingSuffix": "low"},
                                {"thinkingSuffix": "high"},
                            ]
                        }
                    },
                    "defaultAgentModelId": "gemini-4-carbon-high",
                },
            )
        if ":streamGenerateContent" in str(request.url):
            return self.http.Response(403, json=_terminal_403())
        return self.http.Response(404, json={"error": {"message": "unexpected"}})

    def mode(self, name):
        return stat.S_IMODE((self.tokens / name).stat().st_mode)

    def test_terminal_403_quarantines_and_credentials_refuses_offline(self):
        response = self.http.Response(403, json=_terminal_403())
        with self.assertRaises(self.hook.CustomLLMError) as raised:
            self.hook._check(response)
        self.assertEqual(raised.exception.status_code, 403)
        self.assertIn("TOS_VIOLATION", str(raised.exception))
        self.assertIn(APPEAL_URL, str(raised.exception))
        marker = self.tokens / ".disabled"
        self.assertTrue(marker.exists())
        self.assertEqual(self.mode(".disabled"), 0o600)
        saved = json.loads(marker.read_text())
        self.assertEqual(saved["reason"], "TOS_VIOLATION")
        self.assertIn("disabled_at", saved)
        self.assertEqual(saved["appeal_url"], APPEAL_URL)
        self.assertEqual(saved["validation_url"], VALIDATION_URL)

        self.requests.clear()
        with self.assertRaises(self.hook.CustomLLMError) as refused:
            self.hook._credentials()
        self.assertEqual(refused.exception.status_code, 403)
        self.assertIn("Antigravity account disabled: TOS_VIOLATION", str(refused.exception))
        self.assertIn(APPEAL_URL, str(refused.exception))
        self.assertEqual(self.requests, [])  # no refresh/catalog network call

    def test_error_is_pure_parser(self):
        response = self.http.Response(403, json=_terminal_403())
        self.hook._error(403, response.headers, response.text)
        self.assertFalse((self.tokens / ".disabled").exists())

    def test_generate_path_quarantines(self):
        async def drive():
            with self.assertRaises(self.hook.CustomLLMError):
                async for _ in self.hook.handler._generate(
                    model="gemini-4-carbon",
                    messages=[{"role": "user", "content": "Hi"}],
                    optional_params={},
                    logging_obj=object(),
                ):
                    pass

        asyncio.run(drive())
        self.assertTrue((self.tokens / ".disabled").exists())

    def test_bare_429_writes_cooldown_and_request_raises_offline(self):
        response = self.http.Response(429, json=_bare_429())
        with self.assertRaises(self.hook.CustomLLMError) as raised:
            self.hook._check(response)
        self.assertEqual(raised.exception.status_code, 429)
        self.assertTrue((self.tokens / ".cooldown").exists())
        self.assertEqual(self.mode(".cooldown"), 0o600)
        saved = json.loads((self.tokens / ".cooldown").read_text())
        self.assertGreater(saved["until"], time.time())

        self.requests.clear()
        with self.assertRaises(self.hook.CustomLLMError) as refused:
            self.hook._credentials()
        self.assertEqual(refused.exception.status_code, 429)
        self.assertIn("cooldown active", str(refused.exception))
        self.assertEqual(self.requests, [])

    def test_retry_after_429_is_not_quarantined(self):
        response = self.http.Response(429, headers={"Retry-After": "5"}, json=_bare_429())
        with self.assertRaises(self.hook.CustomLLMError) as raised:
            self.hook._check(response)
        self.assertEqual(raised.exception.status_code, 429)
        self.assertIn("retry after 5s", str(raised.exception))
        self.assertFalse((self.tokens / ".cooldown").exists())
        self.assertFalse((self.tokens / ".disabled").exists())

    def test_detailed_429_is_not_bare(self):
        body = _bare_429()
        body["error"]["details"] = [
            {
                "@type": "type.googleapis.com/google.rpc.RetryInfo",
                "retryDelay": "30s",
            }
        ]
        response = self.http.Response(429, json=body)
        with self.assertRaises(self.hook.CustomLLMError):
            self.hook._check(response)
        self.assertFalse((self.tokens / ".cooldown").exists())

    def test_scrubber_text_only(self):
        contents = [
            {
                "role": "user",
                "parts": [
                    {
                        "text": (
                            "x-anthropic-billing-header: billing=1\n"
                            "You are Claude Code, an AI assistant.\u200b\u200f"
                            " Hello\u00a0world\u2060.\n"
                            "Claude Code mentioned in prose stays.\n"
                            "Claude Code is an assistant."
                        )
                    },
                    {
                        "functionCall": {
                            "name": "lookup",
                            "args": {"q": "Claude Code\u00a0\u200b"},
                        }
                    },
                    {
                        "functionResponse": {
                            "name": "lookup",
                            "response": {"text": "Claude Code\u00a0\u200b"},
                        }
                    },
                    {"inlineData": {"mimeType": "image/png", "data": "AAAA"}},
                ],
            }
        ]
        self.hook._scrub_contents(contents)
        text = contents[0]["parts"][0]["text"]
        self.assertNotIn("x-anthropic-billing-header", text)
        self.assertNotIn("\u200b", text)
        self.assertNotIn("\u200f", text)
        self.assertNotIn("\u2060", text)
        self.assertNotIn("\u00a0", text)
        self.assertIn("You are assistant, an AI assistant", text)
        self.assertIn("Claude Code mentioned in prose stays", text)
        self.assertIn("assistant is an assistant.", text)
        self.assertEqual(
            contents[0]["parts"][1]["functionCall"]["args"]["q"],
            "Claude Code\u00a0\u200b",
        )
        self.assertEqual(
            contents[0]["parts"][2]["functionResponse"]["response"]["text"],
            "Claude Code\u00a0\u200b",
        )

    def test_finish_login_success_clears_disabled(self):
        (self.tokens / ".disabled").write_text(
            json.dumps({"reason": "TOS_VIOLATION", "disabled_at": "2026-01-01T00:00:00Z"})
        )
        pending = self.tokens / ".oauth.json"
        pending.write_text(
            json.dumps(
                {
                    "state": "state-1",
                    "verifier": "verifier-1",
                    "tokens": _token_payload(),
                    "expires_at": time.time() + 3600,
                }
            )
        )
        pending.chmod(0o600)
        self.requests.clear()
        with redirect_stdout(io.StringIO()):
            self.hook._finish_login()
        self.assertFalse((self.tokens / ".disabled").exists())
        self.assertTrue((self.tokens / "credentials.json").exists())
        self.assertEqual(stat.S_IMODE((self.tokens / "credentials.json").stat().st_mode) & 0o077, 0)


if __name__ == "__main__":
    unittest.main()
