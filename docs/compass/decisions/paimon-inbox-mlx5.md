---
date: 2026-12-27
principles: [upstream-first]
facts: [nixpkgs-kernel-no-mlx5-tc-offload, connectx6-health-error-at-boot]
---

# paimon-inbox-mlx5

**Choice.** paimon uses the Linux kernel's inbox `mlx5` driver rather than NVIDIA DOCA-OFED (`mlnx-ofed-nixos`), with `NET_TC_SKB_EXT`, `MLX5_CLS_ACT` and `MLX5_SF` enabled via kernel kconfig override (`structuredExtraConfig`). The move was triggered when DOCA-OFED shipped a dummy `mlx5_vdpa` module that blocked hardware vDPA; although raiden-ei later moved off paimon to sandrone, staying on inbox `mlx5` avoids chasing OFED compatibility patches across kernel point releases and keeps kernel-native SR-IOV, switchdev, OVS TC offload and SF support (reserved for future containers).

**Cost & rejected.** Overriding kernel kconfig opts paimon out of the binary cache for its kernel and external kernel modules. Patching `mlnx-ofed-nixos` to compile the kernel's `mlx5_vdpa` against OFED headers worked in a VM test but was rejected as unsupported by NVIDIA and high maintenance.

**Reopen if.** nixpkgs enables `NET_TC_SKB_EXT` (and `MLX5_SF` if containers still need it), allowing paimon to drop its custom kernel override.
