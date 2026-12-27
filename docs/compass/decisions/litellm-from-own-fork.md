---
date: 2026-12-27
---

# litellm-from-own-fork

**Choice.** LiteLLM runs as a container from our own image `ghcr.io/codgician/litellm:my`, built in `codgician/forkit` from upstream `main` plus our unmerged pull requests. Custom LiteLLM patches are managed in `forkit`, not in `overlays/` here.

**Cost & rejected.** The `:my` tag floats outside `flake.lock`, so restarting the container can pull a new build. The nixpkgs `litellm` package was rejected because it lags upstream releases and had Prisma/PostgreSQL connection bugs.
