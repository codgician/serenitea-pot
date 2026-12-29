---
date: 2026-12-27
principles: [upstream-first]
facts: [macos-24-mhz-timer]
depends: [hardware-patches-in-overlays, macos-on-libvirt]
---

# macos-timer-in-kvm

**Choice.** sandrone's kernel carries our own patch for KVM, with which a virtual machine's timer can run at another rate than the host's. QEMU asks for 24 MHz for every macOS machine, and the firmware tells macOS. This changes a single number in macOS, which says from which register its programs read the time.

**Cost & rejected.** An update of the kernel can break the patch, and nobody else maintains it. Each time macOS reads or sets its timer, sandrone's kernel has to step in. Correcting macOS in the places that take 24 MHz for granted costs no speed, but it needs new patches for each macOS version and for each place that turns up; Swift's sleeps and a limit in the kernel were corrected in this way, and sound still did not play. A macOS kernel of our own, built from the source that Apple publishes, would leave the same assumption in Apple's libraries.

**Reopen if.** Linux can set the rate of a guest's timer itself, or macOS follows the rate that the firmware reports.
