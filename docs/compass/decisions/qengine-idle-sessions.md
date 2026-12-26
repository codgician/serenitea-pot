---
date: 2026-12-26
depends: [qengine-on-paimon]
---

# qengine-idle-sessions

**Choice.** QEngine gets as many session slots as it supports, and a large part of the RAM that is free on the host. A session keeps its place on the GPU only while it has a slot. With as many slots as active agents, every other request pushed one out, and once the RAM set aside was full, sessions were lost and had to process their whole prompt again.

**Cost & rejected.** Each slot reserves some GPU memory, which leaves less for very long sessions, but far more than we use. That many requests may also run at the same time, each more slowly. Limiting the slots to the usual number of agents was rejected because of the lost sessions.
