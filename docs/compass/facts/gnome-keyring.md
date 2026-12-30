# GNOME Keyring

## gnome-keyring-login-unlock

At a login with a password, PAM unlocks the keyring daemon that already runs, also one that D-Bus started before anybody logged in. Nothing else has to start or replace a daemon at the login, and killing the running one leaves the keyring locked. The exception is a second daemon started by hand without `--replace`: PAM then unlocks that one, while programs keep asking the first, which stays locked.

- Context: 2026-12-30; gnome-keyring 50.0 with GDM 51.2 on jahoda and odette, where the user's services run before the login
- Evidence: in jahoda's journal PAM unlocked the running daemon at 30 logins of December; the one login that left the keyring locked came after `gnome-keyring-daemon --unlock` by hand, and all three cases were reproduced with a private bus
- Probe: `busctl --user get-property org.freedesktop.secrets /org/freedesktop/secrets/collection/login org.freedesktop.Secret.Collection Locked` after a login
