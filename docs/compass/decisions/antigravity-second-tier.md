---
date: 2026-12-29
supersedes: [no-antigravity-proxy]
principles: [recover-or-report]
---

# antigravity-second-tier

**Choice.** Antigravity is proxied only as the second tier behind `google-ai-plan`, then the paid `google/` tier. A plan-tier 429 falls through to Antigravity instead of billing. The system prompt is folded into the first user content because the upstream 429 was measured on system text and passed in a user turn. The `agy` identity is derived from the packaged binary, not hardcoded. The provider for the plan identifies itself as openclaw. That is deliberate and not a mistake to correct; the reason was not recorded.

**Cost & rejected.** The proxy still copies the Antigravity client's requests and may break when the client changes or violate its terms. This reopens the old ban for the six Gemini families the plan serves, not for Antigravity generally. The qualified `google-ai-plan/<name>` route stays plan-only; only shared names fall back.

**Reopen if.** The plan tier stops failing over, the system-prompt fold stops passing, or the `agy` binary no longer embeds its changelist.
