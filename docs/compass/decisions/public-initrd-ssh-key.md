---
date: 2026-12-27
---

# public-initrd-ssh-key

**Choice.** `modules/nixos/system/common/initrd_ssh_host_ed25519_key` is intentionally committed to this public repository so that any host can enable initrd SSH without prior host-local key setup. Login authorization is controlled solely by `authorizedKeys`.

**Cost & rejected.** Anyone on the network could impersonate a host's initrd SSH server and capture a passphrase typed into it. Generating and managing a separate private initrd host key per machine was rejected.
