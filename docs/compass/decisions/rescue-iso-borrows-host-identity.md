---
date: 2026-12-27
depends: [host-declared-secrets]
---

# rescue-iso-borrows-host-identity

**Choice.** The installer ISO doubles as the rescue system and contains no secrets. To access fleet secrets during recovery, the operator unlocks an installed host with its disk passphrase, and `rescue unlock` borrows that host's SSH host key to decrypt the shared allow-listed secrets into RAM. Login, installation and `omp` must work even before unlocking; hosts mount read-only unless `--rw` is passed; disks moved to another machine are supported. The `rescue` CLI provides only `unlock`, `lock` and `status`—a subcommand exists only when it encodes host metadata that standard tools (`omp`, `nixos-enter`, `rsync`, `zfs send`) do not know.

**Cost & rejected.** Secure Boot must be disabled in firmware to boot the ISO, and adding a host requires rekeying the ISO's shared secrets. Embedding secrets in the ISO, decrypting at boot, and adding `rescue ai`, `rescue enter` or `rescue backup` wrappers were rejected.
