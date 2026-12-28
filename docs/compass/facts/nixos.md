# NixOS

## nixos-container-resolv-conf

A declarative NixOS container copies the host's `/etc/resolv.conf` at startup and ignores its own `networking.nameservers`, even with a private network. `networking.useHostResolvConf = false` turns the copying off.

- Context: 2026-12-26; NixOS declarative containers
- Evidence: <https://github.com/NixOS/nixpkgs/issues/162686>, still open

## nixos-upgrade-boot-skips-activation

`nixos-rebuild boot` installs the boot loader without running activation scripts. With `allowReboot = true`, NixOS auto-upgrade runs `nixos-rebuild boot` first and reboots directly whenever the kernel, initrd or kernel modules changed, so anything maintained by an activation script (such as copying files to a secondary ESP) is missing on that reboot.

- Context: 2026-12-27; nixpkgs 26.11 `nixos/modules/tasks/auto-upgrade.nix`
- Evidence: `auto-upgrade.nix` runs `nixos-rebuild boot` followed by `shutdown -r +1` when booted and built kernels/initrds differ; on 2026-12-20 paimon booted generation 2066 from `/boot-1` after `nixos-rebuild boot` installed 2067 only to `/boot-0`

## nixos-initrd-secrets-not-kept

`boot.initrd.secrets` stores only a string path, not a Nix store GC root, and the boot loader re-copies that path for every retained generation on each rebuild. Once garbage collection removes the flake source tree it came from, every later rebuild fails. Non-secret files such as TPM2-sealed credentials must be shipped through `boot.initrd.systemd.contents`.

- Context: 2026-12-27; nixpkgs 26.11 `nixos/modules/system/boot/stage-1.nix`, lanzaboote
- Evidence: `stage-1.nix:87` converts the source with `toString source`; paimon rebuilds failed three times in September 2026 with `cp: cannot stat '/nix/store/...-source/hosts/nixos/paimon/zroot.cred'`

## nixos-postgresql-target

On NixOS, `postgresql.service` is up before the databases and roles of `ensureDatabases` and `ensureUsers` exist. `postgresql-setup.service` creates them, and `postgresql.target` is reached after it.

- Context: 2026-12-28; nixpkgs 26.11
- Evidence: `nixos/modules/services/databases/postgresql.nix`
