---
date: 2026-12-30
principles: [recover-or-report]
facts: [identity-broker-needs-display, gnome-keyring-login-unlock]
depends: [jahoda-for-the-agent]
---

# jahoda-keyring-at-boot

**Choice.** jahoda restarts at night after some upgrades, and its agents need what is in the login keyring before anybody logs in. A service of the user therefore starts the keyring at boot and unlocks it with the login password, which the machine already has as a secret. That logs nobody in: whoever stands in front of jahoda gets the login screen and needs the password. Face login is gone, so there is no other way in there.

**Cost & rejected.** Whatever runs as the user can read the password and everything in the keyring from boot on. After a restart there is no desktop until somebody logs in, and until then the work account gets no new tokens. Automatic login that locks the screen at once was put off: until the lock is there, the desktop is open to whoever stands in front of it. A keyring without a password was rejected, because the tokens would then lie on the disk in the clear for every program that reads the user's files.

**Reopen if.** The agent has to use the work account after a restart while nobody is there, or runs as another user.
