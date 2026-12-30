# GDM

## gdm-remote-display-needs-polkit

GDM opens a login screen for a remote connection only if polkit allows it, and polkit asks for an administrator by default. The rule that GDM ships allows its own headless sessions, but not GNOME Remote Desktop, so remote login needs a rule for the user of that service.

- Context: 2026-12-30; GDM 51.2 and gnome-remote-desktop 51.0 from nixpkgs
- Evidence: `CreateRemoteDisplay` is checked in `daemon/gdm-display-factory.c`; `20-gdm.rules` matches only `gnome-headless-session@`, and the rules of gnome-remote-desktop do not name the action
- Probe: `pkaction --verbose --action-id org.gnome.displaymanager.displayfactory.manage-user-displays`
