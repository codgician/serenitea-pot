---
date: 2027-01-01
supersedes: [antigravity-explicit-only]
principles: [recover-or-report]
---

# antigravity-provider-dropped

**Choice.** LiteLLM no longer serves Antigravity at all. The custom provider, its `antigravity/<name>` routes, the `antigravity-oauth-client-{id,secret}` secrets, and the `agy` User-Agent derivation are removed. The `agy` CLI and IDE Home Manager modules stay; only the gateway proxy goes.

**Cost & rejected.** No subscription-tier Gemini through the gateway; ordinary `gemini-*` requests go `google-ai-plan` then paid `google/` (and GitHub Copilot where present). Rejected: keeping the proxy as an explicit-only route, and rebuilding it on `agy acp`/headless. The hook held OAuth tokens directly and sent only isolated `streamGenerateContent` calls, without the official runtime's trajectory uploads and Clearcut telemetry chain; restoring it in 2026-12-29 was followed within days by `403 TOS_VIOLATION`. Rebuilding on `agy` was rejected on capacity: each worker needs ~250 MiB and lumine has 3.8 GiB total, already mostly used.

**Reopen if.** A host with >= 8 GiB free memory is available and the ban is lifted, or Antigravity becomes the only provider for a family the paid tier does not serve.
