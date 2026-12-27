---
date: 2026-12-27
---

# platform-settings-in-platform-directories

**Choice.** Platform differences between NixOS and macOS belong in a module's `nixos/` and `darwin/` directories rather than behind `isDarwin` conditionals in `generic/`. Generic modules should not set values that apply only to one platform.

**Cost & rejected.** A module with platform differences is split across up to three files. Branching on `isDarwin` inside `generic/` modules was rejected for new code (older conditionals in `git`, `ssh`, `zsh` and `common` may be cleaned up as touched).
