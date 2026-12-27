---
date: 2026-12-27
principles: [low-mental-load]
---

# matching-packages-from-one-set

**Choice.** Packages that must stay version-matched to each other—kernel packages, out-of-tree kernel modules with their userspace tools (ZFS), and NVIDIA drivers—always come from one package set, the host's own `pkgs`. `pkgs.unstable` is only for standalone packages that nothing else must match. A newer kernel uses the host's own `linuxPackagesFor`, a newer kernel module uses `fromUnstable.kernel`, and a host needing a newer matched stack moves to `stable = false` as a whole.

**Cost & rejected.** Stable hosts wait for the stable release branch to receive newer matched drivers. Mixing `pkgs.unstable.linuxPackages*` into a stable host or guarding mismatches with Nix assertions was rejected because assertions only report drift after the fact rather than preventing it structurally.
