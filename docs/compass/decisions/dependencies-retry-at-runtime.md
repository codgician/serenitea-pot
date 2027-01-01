---
date: 2026-12-28
principles: [recover-or-report]
facts: [nginx-resolves-names-at-start, networkd-online-before-lan-address]
---

# dependencies-retry-at-runtime

**Choice.** A service gets over a dependency that is late or fails for a while, instead of relying on the start order. On the same machine it uses `wants` and `after`, and restarts on failure every 5 s, slowly enough never to reach systemd's start limit. Names and other hosts get no start order at all: they are looked up and retried while the service runs. Storage is the exception. A service must not start without its data, so there it uses a hard requirement.

**Cost & rejected.** A broken service restarts forever instead of ending up as failed, so monitoring has to watch restarts. `requires` was rejected because one failed first start of the dependency cancels the service for good: it never ran, so `Restart=` does not apply, and `systemctl --failed` does not list it. `RestartMode=direct` avoids that, but has to be set on every dependency, including units that nixpkgs owns. Waiting for `network-online.target` does not help: it promises neither an address nor DNS.

**Reopen if.** A service damages its data or gives wrong answers, rather than failing, when it starts before a dependency.
