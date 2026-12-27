---
date: 2026-12-27
facts: [rtx-4090d-no-fp4]
specs: [self-hosted-model-requirements]
---

# gpu-for-the-chat-model

**Choice.** paimon's RTX 4090 D belongs to the chat model alone. Open WebUI runs embeddings on the CPU (`USE_CUDA_DOCKER = "False"`) and parses documents with its built-in loaders. Embedding weights live inside Open WebUI's own data directory rather than pointing at an inference engine's cache.

**Cost & rejected.** Document extraction is simpler than a dedicated OCR service, and embeddings run on CPU. Running a separate vLLM embedding instance, running vLLM on CPU, or keeping `docling-serve` on GPU were rejected because Open WebUI is the only consumer and the GPU memory belongs to the chat model's long context.
