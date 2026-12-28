# nixpkgs

## nixpkgs-kernel-no-mlx5-tc-offload

nixpkgs kernels leave `NET_TC_SKB_EXT` unset, which silently compiles `MLX5_CLS_ACT` (TC flower hardware offload) out of the inbox `mlx5` driver. SR-IOV and switchdev still work, so Open vSwitch falls back to software forwarding without an error.

- Context: 2026-12-27; nixpkgs 26.11 `pkgs/os-specific/linux/kernel/common-config.nix`, ConnectX-6 Dx on paimon
- Evidence: stock `mlx5_core.ko` lacks `mlx5e_configure_flower`; `common-config.nix` sets `MLX5_CORE_EN` without `NET_TC_SKB_EXT` or `MLX5_CLS_ACT`; paimon's overridden kernel has both `y` and offloads 28 `dp:tc` flows
- Probe: `zgrep -E 'NET_TC_SKB_EXT|MLX5_CLS_ACT' /proc/config.gz && sudo ovs-appctl dpctl/dump-flows -m | grep -c dp:tc`

## nixpkgs-contracts-draft

Contracts for NixOS modules, in which a consumer states a `request` and reads a `result` from whichever provider fulfils it, are not part of nixpkgs. The RFC is open, its implementation and the contract for backups are drafts, and their field names still differ. The draft for PostgreSQL carries connection details only and does not order services.

- Context: 2026-12-28; RFC 189 and nixpkgs pull requests 506343 and 522054
- Evidence: <https://github.com/NixOS/rfcs/pull/189>, <https://github.com/NixOS/nixpkgs/pull/506343>, <https://github.com/NixOS/nixpkgs/pull/522054>
