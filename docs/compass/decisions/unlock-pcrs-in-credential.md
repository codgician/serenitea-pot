---
date: 2026-12-27
principles: [values-near-their-cause, low-mental-load]
---

# unlock-pcrs-in-credential

**Choice.** The PCRs bound to a host's TPM2 ZFS unlock live only in its `zroot.cred` header, never as a `pcrs` option in Nix configuration. Changing which PCRs are bound means regenerating `zroot.cred` with `nix run .#mkzfscreds`, applying, and rebooting.

**Cost & rejected.** `mkzfscreds` does not remember per-host overrides across runs, so non-default flags (when used) must be kept accurate in the host's comment. Adding a `pcrs` option to `codgician.system.zfs-unlock` was implemented and rejected because the system never reads it and it creates a second copy that can silently drift from `zroot.cred`.
