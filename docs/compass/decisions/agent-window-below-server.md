---
date: 2026-12-26
facts: [litellm-hosted-vllm-window]
depends: [seppia-on-paimon]
---

# agent-window-below-server

**Choice.** Seppia on paimon accepts 1M tokens, but the model registry advertises half of that. Agents compact their history by the advertised window, so it decides how long sessions grow. A prompt that misses the cache slows every other session until it is processed: about five minutes at 473K tokens and 17 minutes at 1M. Memory is not the limit; a full 1M session leaves a third of the GPU's memory free.

**Cost & rejected.** Agents compact earlier than the server requires. A longer prompt still works when a client sends it on purpose, since LiteLLM does not enforce the window. Advertising all of it was rejected because sessions would grow into the slow range by themselves. 256K was rejected while only one or two agents run at a time.

**Reopen if.** Three or more agents regularly share the model, or an uncached prompt of 1M tokens takes less than five minutes.
