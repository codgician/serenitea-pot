---
date: 2026-12-27
depends: [esp-space-budget]
---

# gpu-unlock-outside-initrd

**Choice.** paimon loads `hardware.gpu-unlock` in stage 2 (`initrd = false`) rather than inside the initrd. Its signed firmware blob adds ~70 MB to every initrd, which previously caused two kernels to overflow paimon's 511 MiB ESPs.

**Cost & rejected.** `gpu_unlock` relies on NVIDIA drivers loading after stage 2 rather than early in initrd. Keeping the module's default `initrd = true` was rejected because it broke boot generation installs on the 511 MiB ESPs.
