---
date: 2026-12-30
---

# nahida-switches-in-place

**Choice.** When a deployment changes nahida, paimon switches it in place instead of restarting the container, so that long sessions in it last until paimon itself reboots.

**Cost & rejected.** Changes to the container's own mounts and devices wait for its next start. Leaving nahida on its old system until paimon reboots (`restartIfChanged = false`) was rejected: updates would arrive late, and paimon, which keeps old systems for seven days, could delete the one nahida still runs.
