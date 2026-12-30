# NUT

## nut-usb-disconnect-hangs-driver

A USB driver of NUT 2.8.5 hangs for good the first time its UPS drops off USB, even if the UPS is back seconds later. It starts libusb before it forks into the background, and closing the device then waits for a libusb thread that did not survive the fork. systemd still shows `upsdrv.service`, `upsd.service` and `upsmon.service` as active, while the host no longer notices a power cut or a low battery. The same wait makes `upsdrv.service` take 90 s to stop. nixpkgs has the fix in nixos-unstable, but not in nixos-26.11.

- Context: 2026-12-30; NUT 2.8.5 and libusb 1.0.30 from nixos-26.11 `0f5b65b`, APC Back-UPS RS 1500G on paimon
- Evidence: stack of the hung driver on paimon, its only thread in `libusb_exit` → `pthread_join`; networkupstools/nut#3437, NixOS/nixpkgs#590050
- Probe: `gh pr view 606259 -R NixOS/nixpkgs --json state` (the backport to nixos-26.11)

## nut-override-needs-ignorelb

`override.battery.charge.low` alone changes only the number NUT shows; whether the battery is low stays the UPS's own verdict, at its own limit. With `ignorelb`, the driver drops that verdict and calls the battery low once the charge is under `battery.charge.low` or the remaining time under `battery.runtime.low`. The Back-UPS RS 1500G reports its own limit of 120 s in the latter, so an aged battery still counts as low in time.

- Context: 2026-12-30; NUT 2.8.5 `usbhid-ups` with an APC Back-UPS RS 1500G
- Evidence: ups.conf(5) and `status_commit` in NUT's `drivers/dstate.c`; with the override at 20, an emulated UPS on battery at 15 % was not low without `ignorelb`
- Probe: `upsc br1500g battery.runtime.low`
