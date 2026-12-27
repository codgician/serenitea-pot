---
date: 2026-12-26
facts: [litellm-hosted-vllm-window]
depends: [glimmer-quality-first]
---

# agent-window-below-server

**Choice.** Seppia on paimon accepts 1M tokens, but the model registry advertises half of that. Agents compact their history by the advertised window, so it decides how long sessions grow. A prompt that misses the cache has to be processed from the start, which takes about five minutes at 473K tokens and 17 minutes at 1M, and slows every other session meanwhile. Memory is not the limit; a full session of 1M tokens leaves a third of the GPU's memory free.

**Cost & rejected.** Agents compact earlier than the server requires. A longer prompt still works when a client sends it on purpose, since LiteLLM does not enforce the window. Advertising all of it was rejected because sessions would grow into the slow range by themselves, and because LiteLLM gives up on a request after ten minutes. 256K was rejected because sessions beyond it still run well.

**Reopen if.** An uncached prompt of 1M tokens takes less than five minutes.
