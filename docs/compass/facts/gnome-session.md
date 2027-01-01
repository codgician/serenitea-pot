# GNOME Session

## gnome-session-restarts-bus

When a desktop ends, `gnome-session` stops the session bus of the user, so that programs without a window end too. Everything of the user on that bus is disconnected, also services that have nothing to do with the desktop. A desktop that starts in the same second, as when GDM stops another one for a login, loses the bus and ends at once, and the login screen comes back.

- Context: 2026-12-31; gnome-session 51.0 with GDM 51.2
- Evidence: `Wants=gnome-session-restart-dbus.service` in `gnome-session-shutdown.target`; in a virtual machine the login failed with that unit and succeeded without it
- Probe: `nix build .#legacyPackages.x86_64-linux.vmTests.jahoda-restart`
