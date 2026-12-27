---
date: 2026-12-27
facts: [modelscope-incomplete-mirror]
---

# modelscope-in-china

**Choice.** Hosts with `codgician.system.common.inChina = true` prefer ModelScope over Hugging Face whenever the model repository is available on ModelScope, without adding per-service switches. Hugging Face is used as the fallback only for repositories ModelScope does not host (such as community refusal-removed weights).

**Cost & rejected.** ModelScope is not a complete mirror of Hugging Face, so availability varies per checkpoint and engines must handle or fall back to Hugging Face when a repository returns 404. Always downloading from Hugging Face on Chinese hosts, or requiring a Chinese mirror to the point of rejecting needed community checkpoints, was rejected.
