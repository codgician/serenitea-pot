---
date: 2026-12-27
principles: [upstream-first]
depends: [packages-in-nur]
---

# python-ai-apps-in-containers

**Choice.** AI serving software built on a heavy Python and CUDA stack (vLLM, SGLang, QEngine, ComfyUI) runs from upstream container images rather than being packaged in `nur-packages`. Self-contained native binaries (such as Seppia) are packaged in `nur-packages`.

**Cost & rejected.** Container images are large and evolve outside `flake.lock` unless pinned by digest. Packaging Python+CUDA inference stacks in Nix or maintaining custom `.Containerfile` builds was rejected because of upstream churn and maintenance cost.
