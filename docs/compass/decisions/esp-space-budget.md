---
date: 2026-12-27
---

# esp-space-budget

**Choice.** New NixOS installations use a 1 GiB ESP (`disks.nix`) while existing hosts keep their 512 MiB ESPs until reinstalled. Hosts carry no boot `specialisation` entries and share the global boot generation limit of 10—both to prevent ESP exhaustion from breaking nightly auto-upgrades. Older generations serve as the fallback path for experiments.

**Cost & rejected.** Older 512 MiB ESP hosts have tight headroom if 10 distinct kernels/initrds diverge simultaneously (mitigated by zstd initrd compression and keeping large firmware such as `gpu_unlock` out of initrd). Per-host generation limits and `without-*` specialisations were rejected because they cluttered the boot menu and multiplied ESP usage per generation.
