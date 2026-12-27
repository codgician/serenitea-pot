---
date: 2026-12-27
facts: [glimmer-engine-quality, glimmer-engine-speed, seppia-kv-format-fallback, vllm-muse-no-constraints]
specs: [self-hosted-model-requirements]
depends: [packages-in-nur]
supersedes: [qengine-on-paimon]
---

# glimmer-quality-first

**Choice.** paimon serves Muse Glimmer 1.5 30B with Seppia, from NVFP4 weights whose refusals were removed. The owner ranks the quality of this model above its speed, and Seppia fixed the most bugs in long agent runs. Its lead is small and not proven, but its weaker round equals the best one of any other engine under the same conditions. Agents use the model at effort `xhigh`: `medium` cost more bugs than any choice of engine did, and `high` was no better. The KV cache format is fixed at `fp8`: failing to start is better than answering from a 2-bit cache unnoticed.

**Cost & rejected.** Agents that share the model wait two to seven times as long as with the other engines. Seppia is tuned for about four of them, at the expense of the slowest answers when there are eight. QEngine is the fastest, but was rejected for its results in long agent runs. vLLM runs the same weights two to three times as fast, but fixed the fewest bugs in its only round, and it neither forces tool calls nor enforces JSON schemas for this model. Seppia is a beta that ships regressions, so its package has no automatic update and each new version is tried by hand. It takes images but no video. QEngine stays configured but disabled.

**Reopen if.** Another engine fixes at least as many bugs as Seppia over several rounds and is clearly faster, or Seppia corrupts answers or tool calls in daily use and no release fixes it.
