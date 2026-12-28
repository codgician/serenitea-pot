# zig

## zig-0-16-clang-23

On macOS, clang 23 refuses to compile the C code that zig 0.16 bootstraps from: it passes `uintptr_t *` where `uint64_t *` is expected, which is now an error. nixpkgs-unstable builds with clang 23 since December 2026, so its zig 0.16 fails on macOS. The stable nixpkgs still builds the same version, and zig 0.17 is not affected.

- Context: 2026-12-26; zig 0.16.0 on aarch64-darwin, nixpkgs-unstable cdaea047fcab
- Evidence: <https://hydra.nixos.org/build/358386957> failed, the first failure since clang moved from 21 to 23
- Probe: open <https://hydra.nixos.org/job/nixpkgs/unstable/zig_0_16.aarch64-darwin> and see whether the latest build succeeded
