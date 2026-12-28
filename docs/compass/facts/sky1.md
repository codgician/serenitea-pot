# CIX Sky1

## sky1-gpt-missed-event

The GPT timer of the CIX Sky1 processor fires only when its counter equals the programmed value, so a deadline that passes while it is being written never fires. Linux relies on this timer to wake processors from deep idle. One missed deadline leaves every processor waiting and hangs the machine.

- Context: 2026-10-30; Radxa Orion O6, CIX's GPT driver on Linux 6.18
- Evidence: commit 23909b62 traces RCU stalls and hard lockups to it; with `sky1-gpt-broadcast.patch`, Linux 7.3 boots and every processor reaches the deepest idle state (commit e9215c66)

## sky1-optee-efi-deadlock

On CIX Sky1, OP-TEE serves the EFI variables, so the firmware's EFI runtime code and the Linux OP-TEE driver are two separate clients of it. When calls from both overlap, OP-TEE can send a wake-up to the wrong client. The other call, such as a firmware TPM command, then waits forever.

- Context: 2026-11-03; Radxa Orion O6
- Evidence: commit 5fdd2107; under combined random number, TPM and EFI variable load the unpatched kernel hung within a minute, and with `efi-optee-serialize.patch` it ran for 30 minutes

## sky1-firmware-power-rails

The CIX Sky1 firmware turns on the power that booting needs, including that of the root SSD, before Linux starts. The Linux GPIO and regulator drivers reset those outputs when they load, which cuts power to the mounted SSD.

- Context: 2026-07-27; Radxa Orion O6 booted with ACPI
- Evidence: the header of `acpi-power-state.patch` describes the SSD failing at its next command; no log was kept

## sky1-usbdp-phy-blank-screen

Loading `phy_cix_usbdp` without the display driver resets a circuit that also drives a DisplayPort output. The screen then stays blank although Linux keeps booting, so the module must not be loaded in initrd on its own.

- Context: 2026-10-31; Radxa Orion O6, Linux 6.18
- Evidence: seen when an earlier initrd of sandrone loaded it, as noted in commit 8a434d3f
