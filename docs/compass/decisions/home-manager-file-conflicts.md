---
date: 2026-12-27
principles: [upstream-first]
---

# home-manager-file-conflicts

**Choice.** A Home Manager file owned exclusively by Nix gets per-file `force = true` when a tool might leave a stale file at that path. One such file stops the whole activation, and unrelated files then stay missing or stale. No global `backupFileExtension` is set, and Nix-owned files do not use activation cleanup scripts; activation merge scripts are used only when both Nix and the program must write the same file.

**Cost & rejected.** Manual edits to a forced file are overwritten without backup. A global `backupFileExtension` was rejected because backup copies accumulate silently and re-block activation on the next conflict; cleanup scripts for Nix-owned files were rejected.
