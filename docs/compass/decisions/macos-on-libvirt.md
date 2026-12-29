---
date: 2026-12-26
facts: [libvirt-vmapple-no-pci, libvirtd-kills-unreadable-guest, macos-guest-disk-growth, macos-guest-upgrade, macos-power-button-at-login, reims-vgpu-compile-process]
depends: [hardware-patches-in-overlays, packages-in-nur]
---

# macos-on-libvirt

**Choice.** raiden-ei, an arm64 macOS machine, runs on sandrone under libvirt and is declared with NixVirt, like the virtual machines of fischl and jahoda. All non-Proxmox hosts then manage virtual machines in the same way. Its QEMU, GPU and firmware come from nur-packages, with the patches that sandrone's hardware and libvirt need, and so do the drivers that macOS loads for this GPU.

Its directory keeps the layout of reims-ctl, which made the machine and which alone can upgrade its macOS. The upgrade, the snapshots and the way back therefore are reims-ctl's own commands, and `raiden-ei-ctl` runs them while the machine is off. The patches for the installed macOS stay beside the disk, not in this repository, and are put into the boot bundle at each start, so that a disk and its patches always belong together. macOS itself therefore neither downloads nor installs updates to its own code, Background Security Improvements included. Malware definitions still arrive by themselves.

**Cost & rejected.** Security fixes for macOS wait until someone runs the upgrade. The definition works around what libvirt does not know about this machine, so an update of libvirt can break it. QEMU carries two patches that only libvirt needs: one for the channel of the guest agent, through which libvirt shuts macOS down, and one that keeps a restart of libvirtd from killing the machine. Upstream runs its machines with reims-ctl and has no use for them, so we port them to each new QEMU. QEMU runs without libvirt's sandbox. A changed definition waits for the next start, because NixVirt can only apply it at once by cutting the power. libvirt's own snapshots and suspend do not work with this machine. A systemd service that runs QEMU itself has none of these problems, but it would be a second way to run virtual machines, and it would need reims-ctl for upgrades just the same. If libvirt has to go, that service replaces it, and not reims-ctl: reims-ctl does not take this machine's model or its partial SIP, and it changes the settings of its machines by itself when it is updated.

**Reopen if.** libvirt refuses the definition after an update and no small change repairs it, or one of the two patches cannot be ported to a new QEMU.
