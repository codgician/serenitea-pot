# GNOME Remote Desktop

## grdctl-system-logs-password

`grdctl --system` runs itself again through `pkexec`, which writes the whole command line to the journal. A password set that way ends up in the log.

- Context: 2026-12-30; gnome-remote-desktop 51.0 on jahoda
- Evidence: after `grdctl --system status`, the journal has a line of pkexec with the user and the full command
- Probe: `sudo grdctl --system status; sudo journalctl -t pkexec -n 1`

## grd-misses-nvidia-libraries

The package in NixOS 26.11 does not look for NVIDIA's encoder where NixOS keeps the driver. Without a library path that names that directory, the picture is encoded on the processor. nixpkgs has fixed this on `master` ([#607553](https://github.com/NixOS/nixpkgs/pull/607553)).

- Context: 2026-12-30; gnome-remote-desktop 51.0 from nixpkgs 26.11 on jahoda, with NVIDIA's driver
- Evidence: the daemon logged `Cannot load libnvidia-encode.so.1`, and with the path set `Initialization of CUDA was successful`
- Probe: `grep -c opengl-driver` on the daemon in the package; more than 0 means that the fix has arrived
