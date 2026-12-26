---
date: 2026-12-26
principles: [upstream-first]
---

# packages-in-nur

**Choice.** Software that nixpkgs lacks, including nixpkgs-unstable, is packaged in `codgician/nur-packages`, and packaging mistakes are fixed there. `overlays/` holds only the patches we cannot avoid.

**Cost & rejected.** A packaging fix needs a change in another repository and an input update here. Working around a broken package in this repository was rejected. `overlays/24-redrix-firmware` is an exception: it packages files that only odette uses.
