# sops-nix

## sops-nix-restart-starts-unit

Under sops-nix's default activation-script mode (`useSystemdActivation = false`), `restartUnits` writes to `/run/nixos/activation-restart-list`, which `switch-to-configuration` starts even if the unit was previously inactive. Services with `autoStart = false` (such as sing-box on odette) must pass an empty `restartUnits` list so a secret update does not start them.

- Context: 2026-12-27; pinned sops-nix `031cadb3` and nixpkgs 26.11 `switch-to-configuration-ng`
- Evidence: `sops-install-secrets/main.go` writes `/run/nixos/activation-restart-list` (using `try-restart` only under systemd activation), and `switch-to-configuration-ng/src/main.rs:2284` starts inactive units from that list
- Probe: `nix eval .#nixosConfigurations.odette.config.sops.useSystemdActivation`
