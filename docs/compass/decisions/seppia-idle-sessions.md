---
date: 2026-12-28
facts: [seppia-cache-stalls]
depends: [glimmer-quality-first]
---

# seppia-idle-sessions

**Choice.** Seppia keeps the caches of sessions that lost their place on the GPU in at most 16 GiB of RAM, and not on disk. The limit starts small because the model has not been in real use yet; it is raised once sessions turn out to be read again often. The disk cache is off because it stops all sessions whenever one of them finishes a turn, which 4 to 8 parallel agents do all the time.

**Cost & rejected.** A session that pauses while others work is read again sooner: after about a minute when several sessions of 100,000 tokens keep the GPU busy. After a restart of Seppia, every session is read again. 64 GiB would let a session pause four times as long, but takes RAM for a need that has not shown. Without a limit, Seppia takes most of the RAM that is free when it starts, which was between 71 and 132 GB.

**Reopen if.** Sessions are read again often in daily use, or Seppia writes to disk without stopping other sessions.
