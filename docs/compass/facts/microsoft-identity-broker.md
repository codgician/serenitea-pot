# Microsoft identity broker

## identity-broker-needs-display

The broker that hands out tokens of the work account exits as soon as it starts when there is no display. An unlocked keyring does not change that, so without a desktop programs get no token from it. A desktop started by a login over RDP is enough.

- Context: 2026-12-30; microsoft-identity-broker 3.0.4 on jahoda, with the login keyring unlocked and no desktop running
- Evidence: a call of `getAccounts` on the session bus ended with `Remote peer disconnected`, and the broker's journal has `cannot open display:` and exit status 1; in a desktop started over RDP it answered requests for tokens
- Probe: `busctl --user introspect com.microsoft.identity.broker1 /com/microsoft/identity/broker1` after `systemctl stop gnome-headless-session@codgi`, while nobody is logged in
