# Self-Hosted Model

## self-hosted-model-requirements

The model that paimon serves must accept images (multimodal), offer at least 256K tokens of context, have refusals removed, and perform well on agentic coding where one session spawns 2 to 4 subagents. Quality ranks above speed: speed is pushed only as far as quality allows, and context, image input or answer quality are never traded away for throughput.

A change to the quantization format, KV cache precision, or refusal-removal method counts as a quality change and must be tested on long, hard agentic tasks before switching. INT quantizations start at a disadvantage because of observed repetition-loop risks in earlier models.
