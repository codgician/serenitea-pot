# Home Manager

## home-manager-conflict-stops-activation

Home Manager checks every target file before linking any. A single existing unmanaged file aborts the entire user activation, leaving unrelated files (such as `.zshrc`) missing or stale.

- Context: 2026-12-27; pinned Home Manager on nahida (persistent `/home`, impermanent root)
- Evidence: `modules/files/check-link-targets.sh` collects every clobber error before linking and skips paths with `force = true`; hit twice on nahida (`.config/gh/config.yml` in August 2026 and `.copilot/settings.json` in September 2026), both surfacing as a missing zsh config
- Probe: `journalctl -b -u home-manager-codgi.service`
