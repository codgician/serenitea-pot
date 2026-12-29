---
date: 2026-12-27
principles: [upstream-first]
---

# packages-in-nur

**Choice.** General-purpose software we intend to maintain long term—packages nixpkgs lacks or packaging fixes we own—lives in `codgician/nur-packages`. `overlays/` holds three things only: temporary workarounds for upstream breakage we do not intend to maintain (with the removal condition noted, cleaned up on NixOS release bumps), repository-wide preferences specific to this flake (taking selected packages from `nixpkgs-unstable`, CUDA settings, and host-only firmware such as `overlays/24-redrix-firmware`), and the patches that only our own hardware needs.

**Cost & rejected.** Long-term packaging fixes require a change in another repository and a flake input update here, while temporary overlays can go stale between releases. Working around a broken NUR package here was rejected; mixing long-term custom packages into `overlays/` was also rejected.
