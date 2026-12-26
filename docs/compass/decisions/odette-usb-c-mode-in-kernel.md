---
date: 2026-12-26
principles: [upstream-first]
---

# odette-usb-c-mode-in-kernel

**Choice.** On odette, Linux chooses the USB-C mode (USB4, Thunderbolt or DisplayPort). The embedded controller cannot tell whether Linux is ready, so when it chose by itself it could decide before Linux had loaded that a device has no Thunderbolt 4. We do not change coreboot to describe the USB4 ports either; the kernel should find them the way it does on other platforms.

**Cost & rejected.** This takes six kernel patches: three from the kernel mailing lists and three of our own. Letting the embedded controller choose was rejected because it did not work reliably.
