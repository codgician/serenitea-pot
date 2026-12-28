# macOS

## macos-24-mhz-timer

macOS takes for granted, in its kernel and in many of its libraries, that its timer counts at 24 MHz, whatever the firmware reports. Apple's own hypervisor gives every macOS guest such a timer. At 1 GHz every wait that macOS counts in ticks is about 42 times too short: Swift's sleeps end at once, no sound plays, High Performance screen sharing ends after a few seconds for want of its sound, and the kernel panics with "Debugger synch pending" when a CPU takes longer than 24 ms to stop.

Arm lets a hypervisor shift a guest's counter, but not scale it, and KVM of Linux 7.3 has no way to give a guest another rate than the host's.

- Context: 2026-12-27; macOS 27.3.1 on sandrone, whose timer runs at 1 GHz
- Evidence: with one virtual CPU starved while macOS recorded its threads, the kernel panicked after 1 s, and not in three runs of 15 s with the limit set to one second; Core Audio asks for real-time threads of 1200 ticks, 50 µs at 24 MHz, and the kernel refuses less than 50 µs, but with that limit lowered to 1200 ticks the audio stream started and the screen stayed shared; [Apple's macOS 15 release notes](https://developer.apple.com/documentation/macos-release-notes/macos-15-release-notes), entry 84639494, on the timer that guests get
- Probe: `sysctl hw.tbfrequency` in the guest shows the timer's frequency

## macos-sound-card

macOS plays no sound without an output device. This also holds for High Performance screen sharing, which sends the sound to the other Mac and needs no device itself. Any sound card will do, even one whose sound QEMU throws away.

- Context: 2026-12-28; macOS 27.3.1 in QEMU's `vmapple` machine, shared with macOS 27.3.1
- Evidence: without a sound card, `afplay` ended with `AudioQueueStart failed (-66680)` while the screen was shared; with `virtio-sound-pci` on QEMU's `none` backend, the other Mac played all 120 steps of a tone of 60 s in order and without a gap

## macos-missing-isb

macOS's kernel tests whether it can write to an address, and reads the CPU's answer without an `isb` in between. Apple's CPUs give the right answer even so, but a Cortex-A720 gives that of the test before. The kernel then copies a page in a way that does not allow for a page that is missing, and panics with "Kernel data abort". Finder ran into this whenever it copied a large application from a disk image.

- Context: 2026-12-27; macOS 27.3.1 on sandrone, whose Cortex-A520 cores are not affected
- Evidence: in a small guest on a Cortex-A720 more than 99.9 % of the answers were stale without the `isb`, and none with it; three copies of BlueBubbles in Finder ended in a panic; of ten with the `isb` none did, eight matched the original, and two, during which a second test used the same machine, did not finish
- Probe: once Apple has changed the code, the patch in `raiden-ei.plist` finds nothing, and the firmware writes `patch for com.apple.kernel: 0 replaced` to the serial port

## macos-guest-upgrade

An arm64 macOS guest cannot upgrade its own system. `reims-ctl upgrade` does it from outside while the guest is off: it writes the new macOS around the guest's data. A macOS boots only with patches that were made for it. The upgrade writes new ones to `config.cpio`, beside the disk.

- Context: 2026-12-27; reims-ctl 739e76a3 and 90f89769, libvirt 12.8.0
- Evidence: copies of guests with macOS 15.6.1 and 27.3 started under libvirt with 27.3.1 and all test files after the upgrade; with the patches of 15.6.1 the upgraded one did not start. reims-ctl fbc266bd has no such command yet

## macos-guest-disk-growth

When macOS grows its own APFS container, it moves structures inside it, and `reims-ctl upgrade` then refuses the disk for good. The disk has to grow while the guest is off, as part of an upgrade.

- Context: 2026-12-27; macOS 27.3.1, reims-ctl 739e76a3
- Evidence: after `diskutil apfs resizeContainer` the upgrade refused a copy of raiden-ei's disk with `a container laid out another way than reims-restore's`; a copy that a patched upgrade had grown from 100 GiB to 128 GB was accepted again

## macos-power-button-at-login

At the login window macOS ignores the power button, but it shuts down when QEMU's guest agent asks it to. It starts its agent only when the machine has the agent's channel.

- Context: 2026-12-26; arm64 macOS 27.3.1 on QEMU 11.2
- Evidence: 75 s after `virsh shutdown --mode acpi` raiden-ei was still running; `--mode agent` turned it off in 8 s
