---
date: 2026-12-31
principles: [recover-or-report]
facts: [identity-broker-needs-display, gdm-headless-unit-on-nixos, gdm-remote-login-joins-headless, gnome-session-restarts-bus]
depends: [jahoda-for-the-agent, jahoda-keyring-at-boot, jahoda-remote-login]
---

# jahoda-desktop-at-boot

**Choice.** After a restart at night, the agent needs the work account again, and the identity broker needs a desktop for that. A GNOME desktop of the owner therefore starts at boot, without a login and without a monitor. The monitor of jahoda keeps showing the login screen. When he logs in over RDP he lands in this very desktop. When he logs in at the machine, GNOME asks him to stop the other one first, and it comes back after he has logged out.

Two things pulled apart. A machine that comes back by itself is at work again before he knows that it restarted. A machine that waits for his password gives less away when somebody takes it. It restarts without him, so it also comes back without him.

**Cost & rejected.** From boot on, what he is signed in to works without him, where the work account used to wait for his login. Logging in at the machine closes the programs in the other desktop. The bus of the user now outlives a desktop, and so may programs that GNOME would have ended with it. While he has another desktop, the unit waits for its end, and shows as active although its own desktop is not there. Automatic login with an immediate lock was rejected: the desktop is open on the monitor until the lock is there, a crash of the lock would open it, and a login over RDP would have to stop it. A second RDP service inside the desktop was rejected, because the login screen already leads there. A password sealed by the TPM was rejected, because nothing would be gained.

**Reopen if.** GDM starts such a desktop only with a password, the agent runs as another user, or the broker works without a display.

**Unverified.** Whether Microsoft's broker hands out tokens in a desktop that nobody has logged in to; in one started by a login over RDP it does.
