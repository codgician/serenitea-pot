---
date: 2026-12-27
principles: [upstream-first]
---

# odette-coreboot-upstream-release

**Choice.** odette's coreboot is built from MrChromebox's release branch, without a fork of our own. Moving to a newer release branch, or to a newer EDK2 commit, is done by hand after review. Only the embedded controller firmware keeps a fork, because its patches have no upstream home.

**Cost & rejected.** We wait for upstream releases, and upstream does not measure the boot loader or the partition table into the TPM. Keeping our own TPM patches on a fork of coreboot and EDK2 was rejected once release 2612 supported the machine's TPM itself.

**Reopen if.** The release branch breaks sleep, hibernation or TPM unlocking on odette and upstream does not fix it.
