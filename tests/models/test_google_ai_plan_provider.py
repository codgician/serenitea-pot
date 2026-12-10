"""Offline wire-contract test. Run with the proxy's Python/LiteLLM environment."""

import asyncio
import base64
import hashlib
import hmac
import io
import json
import os
import socket
import stat
import sys
import tempfile
import time
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest.mock import patch
from urllib.parse import parse_qs, urlencode, urlsplit

HOOKS = Path(__file__).resolve().parents[2] / "modules/nixos/services/litellm/hooks"
MODEL = "google-ai-plan/gemini-4-carbon"
CLIENT_ID = "offline-desktop-client.invalid"
USER_AGENT = "openclaw/2026.9.5"
CLIENT_SECRET = "synthetic-offline-secret"
TOKEN_URL = "https://oauth2.googleapis.com/token"
INTERACTIONS = (
    "https://generativelanguage.googleapis.com/v1beta/interactions:createPerUserQuota"
)
SCOPE = "https://www.googleapis.com/auth/generative-language.peruserquota"
DENIAL = (
    "This service has been disabled in this account for violation of Terms of Service. "
    "Please submit an appeal to continue using this product."
)
SSE = b"""data: {"event_type":"step.start","index":0,"step":{"type":"model_output"}}

data: {"event_type":"step.delta","index":0,"delta":{"type":"text","text":"Hello"}}

data: {"event_type":"step.delta","index":0,"delta":{"type":"text","text":" world"}}

data: {"event_type":"step.stop","index":0}

data: {"event_type":"interaction.completed","interaction":{"status":"completed","usage":{"total_input_tokens":17,"total_output_tokens":5,"total_tokens":22}}}

data: [DONE]

"""


def b64url(data):
    return base64.urlsafe_b64encode(data).rstrip(b"=").decode("ascii")


def decode64(text):
    return base64.urlsafe_b64decode(text + "=" * (-len(text) % 4))


class GooglePlanTest(unittest.TestCase):
    def setUp(self):
        # Sandbox before importing LiteLLM: even model-map discovery or an accidental
        # built-in provider must not see the user's environment or contact a server.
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
                    "GOOGLE_AI_PLAN_OAUTH_CLIENT_ID": CLIENT_ID,
                    "GOOGLE_AI_PLAN_OAUTH_CLIENT_SECRET": CLIENT_SECRET,
                    "GOOGLE_AI_PLAN_TOKEN_DIR": str(self.tokens),
                    "GOOGLE_AI_PLAN_USER_AGENT": USER_AGENT,
                },
                clear=True,
            )
        )
        self.enterContext(patch.object(sys, "path", [str(HOOKS), *sys.path]))
        import google_ai_plan_provider
        import httpx
        import litellm

        self.hook = google_ai_plan_provider
        self.sdk = litellm
        self.http = httpx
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
        self.proofs = []
        self.requests = []
        self.interactions = 0

    def verify_proof(self, request):
        from cryptography.hazmat.primitives import hashes
        from cryptography.hazmat.primitives.asymmetric import ec
        from cryptography.hazmat.primitives.asymmetric.utils import encode_dss_signature

        h, p, sig = request.headers["DPoP"].split(".")
        header, claims = json.loads(decode64(h)), json.loads(decode64(p))
        self.assertEqual(header["typ"], "dpop+jwt")
        self.assertEqual(header["alg"], "ES256")
        jwk = header["jwk"]
        self.assertEqual(set(jwk), {"kty", "crv", "x", "y"})
        self.assertEqual((jwk["kty"], jwk["crv"]), ("EC", "P-256"))
        key = ec.EllipticCurvePublicNumbers(
            int.from_bytes(decode64(jwk["x"]), "big"),
            int.from_bytes(decode64(jwk["y"]), "big"),
            ec.SECP256R1(),
        ).public_key()
        raw = decode64(sig)
        self.assertEqual(len(raw), 64)
        key.verify(
            encode_dss_signature(
                int.from_bytes(raw[:32], "big"), int.from_bytes(raw[32:], "big")
            ),
            f"{h}.{p}".encode("ascii"),
            ec.ECDSA(hashes.SHA256()),
        )
        self.assertEqual(claims["htm"], request.method)
        self.assertEqual(claims["htu"], str(request.url))
        self.assertAlmostEqual(claims["iat"], time.time(), delta=60)
        if self.proofs:
            self.assertEqual(self.proofs[0][0], jwk)
        self.assertTrue(claims["jti"])
        self.assertNotIn(claims["jti"], [previous["jti"] for _, previous in self.proofs])
        self.proofs.append((jwk, claims))
        return claims

    def token_response(self, request):
        claims = self.verify_proof(request)
        self.assertEqual(request.headers["User-Agent"], USER_AGENT)
        form = parse_qs(request.content.decode())
        self.assertEqual(form["client_id"], [CLIENT_ID])
        self.assertTrue(form["client_secret"] == [CLIENT_SECRET])
        if form["grant_type"] == ["authorization_code"]:
            self.assertEqual(form["code"], ["offline-code"])
            self.assertEqual(form["redirect_uri"], self.auth["redirect_uri"])
            verifier = form["code_verifier"][0]
            self.assertRegex(verifier, r"^[A-Za-z0-9._~-]{43,128}$")
            challenge = b64url(hashlib.sha256(verifier.encode()).digest())
            self.assertEqual(self.auth["code_challenge"], [challenge])
            self.assertEqual(
                claims["jti"], b64url(hashlib.sha256(b"offline-code").digest())
            )
            identity = {
                "iss": "https://accounts.google.com",
                "aud": CLIENT_ID,
                "sub": "offline-subject",
                "nonce": self.auth["nonce"][0],
                "exp": int(time.time()) + 3600,
            }
            # The synthetic ID token comes directly from this mock token endpoint.
            header = b64url(b'{"alg":"HS256","typ":"JWT"}')
            unsigned = f"{header}.{b64url(json.dumps(identity).encode())}"
            signature = hmac.digest(CLIENT_SECRET.encode(), unsigned.encode(), "sha256")
            id_token = f"{unsigned}.{b64url(signature)}"
            return self.http.Response(
                200,
                headers={"DPoP-Nonce": "offline-initial-nonce"},
                json={
                    "access_token": "offline-access-1",
                    "refresh_token": "offline-refresh-1",
                    "expires_in": 1,
                    "scope": SCOPE,
                    "id_token": id_token,
                },
            )
        self.assertEqual(form["grant_type"], ["refresh_token"])
        self.assertEqual(form["refresh_token"], ["offline-refresh-1"])
        if len(self.proofs) == 2:
            self.assertEqual(claims["nonce"], "offline-initial-nonce")
            return self.http.Response(
                400,
                headers={"DPoP-Nonce": "offline-challenge"},
                json={"error": "use_dpop_nonce"},
            )
        self.assertEqual(len(self.proofs), 3)
        self.assertEqual(claims["nonce"], "offline-challenge")
        return self.http.Response(
            200,
            json={
                "access_token": "offline-access-2",
                "refresh_token": "offline-refresh-2",
                "expires_in": 3600,
            },
        )

    def respond(self, request):
        self.requests.append(request)
        self.assertEqual(request.method, "POST")
        if str(request.url) == TOKEN_URL:
            return self.token_response(request)
        self.assertEqual(str(request.url), INTERACTIONS)
        self.assertEqual(request.headers["Authorization"], "Bearer offline-access-2")
        self.assertEqual(request.headers["User-Agent"], USER_AGENT)
        payload = json.loads(request.content)
        self.assertEqual(payload["model"], "gemini-4-carbon")
        self.assertIs(payload["stream"], True)
        self.interactions += 1
        if self.interactions == 1:
            return self.http.Response(
                200, headers={"Content-Type": "text/event-stream"}, content=SSE
            )
        return self.http.Response(
            403,
            json={
                "error": {
                    "code": 403,
                    "status": "PERMISSION_DENIED",
                    "message": DENIAL,
                    "details": [
                        {
                            "@type": "type.googleapis.com/google.rpc.ErrorInfo",
                            "reason": "TOS_VIOLATION",
                        }
                    ],
                }
            },
        )

    def login(self):
        out = io.StringIO()
        with redirect_stdout(out), redirect_stderr(io.StringIO()):
            self.hook._start_login()
        (url,) = [
            word
            for word in out.getvalue().split()
            if word.startswith("https://accounts.google.com/")
        ]
        self.auth = parse_qs(urlsplit(url).query)
        self.assertEqual(self.auth["response_type"], ["code"])
        self.assertEqual(self.auth["client_id"], [CLIENT_ID])
        self.assertEqual(self.auth["code_challenge_method"], ["S256"])
        self.assertIn(SCOPE, self.auth["scope"][0].split())
        self.assertNotIn("client_secret", self.auth)
        self.assertNotIn("code_verifier", self.auth)
        redirect = self.auth["redirect_uri"][0]
        self.assertIn(urlsplit(redirect).hostname, ("127.0.0.1", "localhost", "::1"))
        callback = redirect + "?" + urlencode(
            {"code": "offline-code", "state": self.auth["state"][0]}
        )
        self.assertEqual(stat.S_IMODE(self.tokens.stat().st_mode), 0o700)
        self.check_private_files()
        with patch("builtins.input", return_value=callback), redirect_stdout(io.StringIO()):
            self.hook._finish_login()
        self.check_private_files()

    def check_private_files(self):
        files = list(self.tokens.iterdir())
        self.assertTrue(files)
        for path in files:
            self.assertEqual(stat.S_IMODE(path.stat().st_mode) & 0o077, 0)

    async def route(self):
        sdk = self.sdk
        provider = {"provider": "google-ai-plan", "custom_handler": self.hook.handler}
        with (
            patch.object(sdk, "custom_provider_map", [provider]),
            patch.object(sdk, "provider_list", list(sdk.provider_list)),
            patch.object(sdk, "_custom_providers", list(sdk._custom_providers)),
        ):
            sdk.utils.custom_llm_setup()
            deployment = {
                "model_name": MODEL,
                "litellm_params": {
                    "model": MODEL,
                    "input_cost_per_token": 0,
                    "output_cost_per_token": 0,
                },
                "model_info": {"reasoning_effort_levels": ["low", "high"]},
            }
            router = sdk.Router(model_list=[deployment], num_retries=0)
            messages = [{"role": "user", "content": "Hi"}]
            stream = await router.acompletion(
                model=MODEL,
                messages=messages,
                stream=True,
                stream_options={"include_usage": True},
            )
            chunks = [chunk async for chunk in stream]
            choices = [choice for chunk in chunks for choice in chunk.choices]
            deltas = [c.delta.content for c in choices if c.delta.content]
            self.assertEqual(deltas, ["Hello", " world"])
            self.assertIn("stop", [choice.finish_reason for choice in choices])
            usage = next(c.usage for c in reversed(chunks) if getattr(c, "usage", None))
            self.assertEqual(
                (usage.prompt_tokens, usage.completion_tokens, usage.total_tokens),
                (17, 5, 22),
            )
            with self.assertRaises(sdk.PermissionDeniedError) as denied:
                await router.acompletion(model=MODEL, messages=messages)
            self.assertEqual(denied.exception.status_code, 403)
            message = str(denied.exception)
            self.assertIn(DENIAL, message)
            self.assertIn("TOS_VIOLATION", message)
            self.assertNotRegex(message.lower(), r"eligib|not on (?:the |a )?plan")

    def test_oauth_refresh_stream_and_denial(self):
        self.login()
        asyncio.run(self.route())
        self.assertEqual(len(self.proofs), 3)
        self.assertEqual(self.interactions, 2)
        self.check_private_files()
        saved = json.loads((self.tokens / "credentials.json").read_text())
        self.assertEqual(saved["refresh_token"], "offline-refresh-2")
        private = saved["dpop_key"]["d"].encode()
        for request in self.requests:
            self.assertFalse(private in request.content or private in str(request.url).encode())
            self.assertFalse(any(private in value for _, value in request.headers.raw))
            if "DPoP" in request.headers:
                header, payload, _ = request.headers["DPoP"].split(".")
                self.assertFalse(private in decode64(header) or private in decode64(payload))


if __name__ == "__main__":
    unittest.main()
