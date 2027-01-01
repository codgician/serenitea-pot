# GDM

## gdm-remote-display-needs-polkit

GDM opens a login screen for a remote connection only if polkit allows it, and polkit asks for an administrator by default. The rule that GDM ships allows its own headless sessions, but not GNOME Remote Desktop, so remote login needs a rule for the user of that service.

- Context: 2026-12-30; GDM 51.2 and gnome-remote-desktop 51.0 from nixpkgs
- Evidence: `CreateRemoteDisplay` is checked in `daemon/gdm-display-factory.c`; `20-gdm.rules` matches only `gnome-headless-session@`, and the rules of gnome-remote-desktop do not name the action
- Probe: `pkaction --verbose --action-id org.gnome.displaymanager.displayfactory.manage-user-displays`

## gdm-headless-unit-on-nixos

GDM can start a desktop without a monitor and without a password through its unit `gnome-headless-session@USER`. On NixOS that unit never starts, because it requires `gdm.service`, which NixOS masks in favour of `display-manager.service`. The polkit rule of GDM allows such a desktop only to a unit of that name, and only for the user in it.

- Context: 2026-12-31; GDM 51.2 from nixpkgs 26.11
- Evidence: `Requires=gdm.service` in `gnome-headless-session@.service`, `systemd.services.gdm.enable = false` in `nixos/modules/services/display-managers/gdm.nix`, and the rule in `20-gdm.rules`
- Probe: `systemctl show gdm.service -p LoadState`

## gdm-remote-login-joins-headless

A login over RDP continues in the headless desktop of the same user, if there is one, and disconnecting leaves it running. A login at the machine does not: GDM offers to stop the other desktop. It does not start a headless desktop while the user has any other.

- Context: 2026-12-31; GDM 51.2, GNOME Shell 51.1 and gnome-remote-desktop 51.0
- Evidence: `are_sessions_compatible` in `daemon/gdm-manager.c` and `gdm_display_factory_on_user_display_creation` in `daemon/gdm-display-factory.c`; seen in a virtual machine
- Probe: `nix build .#legacyPackages.x86_64-linux.vmTests.jahoda-restart`
