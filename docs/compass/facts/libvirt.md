# libvirt

## libvirt-vmapple-no-pci

libvirt takes QEMU's `vmapple` machine for one without a PCI bus and refuses PCI devices on it, although the machine has one. It accepts a device that is declared for virtio-mmio, and `<qemu:override>` can then turn that device into the PCI device that macOS needs.

- Context: 2026-12-26; libvirt 12.8.0, QEMU 11.2
- Evidence: without the overrides, defining raiden-ei failed with `XML error: No PCI buses available`; with them it boots with its disks, network and guest agent
- Probe: `virsh define` a domain with `machine="vmapple"` and a virtio disk without an address

## libvirtd-kills-unreadable-guest

When libvirtd restarts, it takes over the guests that still run, and it kills one whose state it cannot read. QEMU's `vmapple` machine gives two drives the same device name, which libvirt does not accept. Our QEMU package has a patch for it.

- Context: 2026-12-27; libvirt 12.8.0, QEMU 11.2
- Evidence: after `systemctl restart libvirtd` the running raiden-ei was off, with `shutting down, reason=daemon` and `Duplicate block info` in the logs; with the patch it ran on through three restarts
- Probe: `systemctl restart libvirtd` while raiden-ei runs

## libvirt-dead-qemu

libvirt's `on_crash` covers only a guest that reports a panic. When QEMU itself dies, the guest stays off, and nothing but the `release` hook, with the reason `crashed`, tells of it.

- Context: 2026-12-27; libvirt 12.8.0
- Evidence: after `kill -9` of QEMU the domain was still `shut off (crashed)` 30 s later; with the hook a new QEMU ran after 1 to 5 s
