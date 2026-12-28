---
date: 2026-12-29
---

# no-copy-off-paimon-yet

**Choice.** The data on paimon is protected by redundant ZFS pools and by snapshots, and has no copy on another machine. The owner has no room for one, and disks cost too much at the moment.

**Cost & rejected.** A snapshot lives in the pool it protects, so losing a pool, the machine or the home loses the data for good. A dataset without `com.sun:auto-snapshot=true` is not even protected against deletion or a bad upgrade.

**Reopen if.** Disks or storage elsewhere become affordable.
