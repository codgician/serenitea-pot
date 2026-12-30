---
date: 2026-12-30
depends: [hosts-follow-main]
---

# sandrone-upgrade-can-wait

**Choice.** An agent that works on sandrone may stop `nixos-upgrade.timer` there whenever the nightly upgrade would get in the way, without asking first. The upgrade reboots the machine, and work is not to be rushed or cut short for it. The agent starts the timer again when the work is done.

**Cost & rejected.** Until then sandrone does not get what reaches `main`. The timer makes up for a missed run: started after its hour has passed, it upgrades and reboots at once, and raiden-ei goes down with sandrone. So it is started again at a moment when nobody uses either of them. Asking each time was the habit before.

**Reopen if.** The timer is found to have stayed off after the work was done.
