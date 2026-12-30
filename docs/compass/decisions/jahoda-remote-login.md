---
date: 2026-12-30
facts: [identity-broker-needs-display]
depends: [jahoda-for-the-agent, jahoda-keyring-at-boot]
---

# jahoda-remote-login

**Choice.** The owner often uses jahoda from another machine, while Edge with the work profile, Intune and the tokens of the work account need a desktop there. Its login screen therefore also takes connections over RDP: he logs in with his password from where he is, and that starts the whole desktop, as if he sat in front of it.

**Cost & rejected.** Everybody on a network that jahoda is connected to, also in the office, can try passwords at it, because it runs no firewall. The connection asks for the password before it shows anything, and the login screen asks for it once more. Dropping the first question was rejected: it keeps strangers away from the whole desktop stack behind it. odette does not take remote logins, because it is carried to networks that are not the owner's and runs no firewall either.

**Reopen if.** jahoda gets a desktop without anybody logging in, or somebody else tries passwords at it.

**Unverified.** Whether the identity broker hands out tokens in a desktop that was started remotely.
