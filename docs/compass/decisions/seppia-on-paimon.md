---
date: 2026-12-26
facts: [seppia-kv-format-fallback]
depends: [packages-in-nur]
---

# seppia-on-paimon

**Choice.** paimon serves an abliterated Muse Glimmer 1.5 30B with Seppia instead of Qwen 3.8 with SGLang. Seppia runs the NVFP4 weights with images, tool calls and speculative decoding on the RTX 4090 D, and keeps the prefixes of idle sessions in RAM and on disk, so that switching between long agent sessions does not process them again. The KV cache format is fixed at `fp8`: failing to start is better than answering from a 2-bit cache unnoticed.

**Cost & rejected.** Seppia is a beta that ships regressions, so its package has no automatic update and each new version is tried by hand. It takes images but no video. No SGLang release supports this model yet. vLLM supports it, video included, and is the more mature server, but reusing prefixes beyond the GPU's memory takes extra setup there. SGLang stays configured but disabled, because the two do not fit on the GPU together.

**Reopen if.** Seppia corrupts answers or tool calls in daily use and no release fixes it, or an SGLang release serves these NVFP4 weights with images on an RTX 4090.

**Unverified.** That the abliterated weights refuse less than the original ones; only their other abilities were tried here.
