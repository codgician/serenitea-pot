---
date: 2026-12-31
principles: [recover-or-report]
depends: [jahoda-for-the-agent, jahoda-desktop-at-boot]
---

# jahoda-restarts-when-idle

**Choice.** After an upgrade that changes the kernel, its modules or the initrd, jahoda restarts in the same night, but only once no agent in Herdr has been working for two minutes. If the agents work through the whole night, the restart waits for the next night in which an upgrade succeeds.

Two things pulled apart. A security fix in the kernel protects nothing until the machine restarts. A restart ends what an agent is in the middle of: Herdr opens the conversation again afterwards, but the work in it stops there. Running work goes first, for one night at a time.

**Cost & rejected.** Agents that work every night keep the whole upgrade away for as long, and so does an upgrade that fails on the nights after; only a failed unit says so. Work outside Herdr is not seen, nor is a job that an idle agent left running. Only the restart waits: an upgrade that needs none is switched to at once, and if it changes Herdr or its configuration, every agent stops with it. After a change of the firmware, Secure Boot's keys or a card, the disk waits for its passphrase, and a restart at night leaves the machine there until somebody comes. Restarting only by hand was rejected, because security fixes would then wait for the owner. A lock that every agent takes was rejected: Herdr already knows who is working.

**Reopen if.** A restart has been put off for more than a week, a restart at night left jahoda waiting for the passphrase, an upgrade stopped agents at work, or agents work outside Herdr at night.
