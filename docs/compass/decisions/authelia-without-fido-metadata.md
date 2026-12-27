---
date: 2026-12-27
principles: [upstream-first]
facts: [authelia-mds3-blocks-startup]
---

# authelia-without-fido-metadata

**Choice.** Authelia keeps `webauthn.metadata.enabled = false`. FIDO Alliance MDS3 attestation metadata is an external dependency whose outages or certificate revocations prevent Authelia from starting, and SSO availability for the fleet outweighs hardware-model attestation checks on a personal single-tenant instance.

**Cost & rejected.** Authelia does not verify authenticator vendor metadata or AAGUID revocation lists during WebAuthn registration (Passkey/FIDO2 cryptographic authentication itself is unaffected). Wrapping Authelia in a custom systemd timer plus `ExecStartPre` config-switching fallback script to keep MDS3 non-fatal was rejected because it adds brittle operational glue on the critical login path.

**Reopen if.** Upstream Authelia supports non-fatal FIDO metadata loading (starting and continuing with stale or missing MDS3 data when the upstream service fails).
