---
date: 2026-12-26
---

# no-antigravity-proxy

**Choice.** LiteLLM does not proxy an Antigravity subscription. It reaches Gemini through Google's own APIs, billed to a developer key or to the quota of the Google AI plan. A proxy has to copy the requests of the Antigravity client, which break whenever the client changes and may violate its terms.

**Cost & rejected.** Models and quota that only Antigravity offers are not available through LiteLLM. Such a proxy existed for a few days in November 2026 and was removed.
