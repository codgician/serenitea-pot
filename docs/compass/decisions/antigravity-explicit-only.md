---
date: 2027-01-01
supersedes: [antigravity-second-tier]
principles: [recover-or-report]
---

# antigravity-explicit-only

**Choice.** Antigravity is served only on qualified `antigravity/<name>` routes. Ordinary `gemini-*` requests fall back from `google-ai-plan` to paid `google/` (and, where present, GitHub Copilot), never to Antigravity. The hook and OAuth client remain wired so an explicit request can still use the subscription. The hook facts below still hold when the route is used.

The system prompt is folded into the first user content because the upstream 429 was measured on system text and passed in a user turn. The `agy` identity is derived from the packaged binary, not hardcoded. The provider for the plan identifies itself as openclaw; that is deliberate and not a mistake to correct.

**Cost & rejected.** A plan-tier failure no longer falls through to Antigravity; ordinary Gemini requests bill the paid tier when the plan is unavailable. Keeping Antigravity as a silent second tier was rejected: restoring it on 2026-12-29 was followed within days by `403 TOS_VIOLATION` failures, so the automatic path re-opened the ban instead of absorbing plan failures.

**Reopen if.** The ban is lifted and a probe shows the proxy still passes, or Antigravity becomes the only provider for a family the paid tier does not serve. Also reopen if the system-prompt fold stops passing or the `agy` binary no longer embeds its changelist.
