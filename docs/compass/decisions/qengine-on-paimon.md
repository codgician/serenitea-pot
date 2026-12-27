---
date: 2026-12-26
facts: [glimmer-engine-speed, glimmer-engine-quality]
supersedes: [seppia-on-paimon]
---

# qengine-on-paimon

**Choice.** paimon serves Muse Glimmer 1.5 30B with QEngine, from Meta's own INT4 weights. Several agents share the model, and QEngine finishes about five times as many of their turns per minute as Seppia did, while it answers single questions equally well. INT4 is the format Meta trained for GPUs of this generation. Refusals are removed while the model runs, by projecting a published direction out of its activations, so the weights stay as Meta trained them. QEngine has no API key, so a small proxy checks LiteLLM's key in front of it.

**Cost & rejected.** In long repairs of real code, QEngine fixes slightly fewer bugs than Seppia. We accept that because a failed attempt can be repeated and still finish first. QEngine is young, mostly the work of one person who tests only on RTX 3090 cards. Its image is therefore pinned by digest and updated by hand, after the same tests. Idle sessions live in GPU memory and RAM only, so a restart makes every session process its prompt once more; Seppia kept them on disk. Seppia was rejected for speed: its kernels for the NVFP4 weights stop scaling at about four sessions on this card. NInfer was the closest alternative, but slower at every load, and it rejects forced tool calls. A higher power limit was rejected because it added heat and no speed. Seppia stays configured but disabled as the way back.

**Reopen if.** QEngine corrupts answers or tool calls or crashes in daily use, or another engine finishes clearly more agent turns with the same quality, or fixes as many bugs as Seppia at a speed near QEngine's.

**Unverified.** vLLM runs the weights that Seppia used, and may fix as many bugs. We did not measure its speed on this card.
