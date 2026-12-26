---
date: 2026-12-26
principles: [independent-hosts]
---

# disk-unlock-per-host

**Choice.** Each host's `disks.nix` states its own LUKS unlock order and TPM options, even when two hosts have the same lines. A change of disk layout has to be migrated one machine at a time anyway, so a shared module would only tie the machines together.

**Cost & rejected.** The unlock order is repeated in every host with an encrypted swap volume, and a fix has to be made in each of them. A module for it was proposed and rejected.
