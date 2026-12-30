---
date: 2026-12-30
principles: [upstream-first]
facts: [ambrosia-fast-counter, macos-24-mhz-timer, macos-guest-upgrade]
depends: [macos-on-libvirt]
supersedes: [macos-timer-in-kvm]
---

# macos-timer-in-firmware

**Choice.** macOS on sandrone counts time at 24 MHz because Ambrosia, its firmware, changes macOS's kernel to do so at each start. Ambrosia does this by itself, so neither the firmware nor QEMU nor sandrone's kernel carries a patch of ours for the timer.

**Cost & rejected.** This works only for a macOS whose kernel Ambrosia can change. Any other starts at 1 GHz, with everything that goes wrong there, and nothing on raiden-ei says so. A new version of macOS is therefore first tried on a copy of the disk. A program that asks for the time also enters the kernel for it, which takes 0.41 µs instead of 0.24. Our own patch for KVM ran the timer at 24 MHz whatever the version of macOS, but nobody else maintained it, and it stopped the virtual machine each time macOS's kernel read or set the timer, which made a system call take twice as long.

**Reopen if.** Ambrosia cannot change the kernel of a macOS that raiden-ei needs, or Linux can set the rate of a guest's timer itself.
