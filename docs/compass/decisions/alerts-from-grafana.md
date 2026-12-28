---
date: 2026-12-28
principles: [recover-or-report, independent-hosts, upstream-first]
depends: [dependencies-retry-at-runtime]
---

# alerts-from-grafana

**Choice.** Grafana on paimon decides about every alert and mails it to the operator. The module that owns a metric declares next to it what counts as a problem. A service that should run but does not is mailed at once; everything else waits for one report each morning. Each host exports, from its own configuration, which services it is meant to keep running, so the rules name neither hosts nor services. ZFS and mdadm keep sending their own mail.

**Cost & rejected.** Grafana cannot report that paimon, its mail relay or the network at home is down; only another host can. Watching paimon from lumine was put off: the two are joined by WireGuard, and trouble on that link would look like trouble on paimon. Trouble that passes before the morning is not mailed. The services a host is meant to keep running are read from its built unit files by a script of our own, which knows only part of the syntax of systemd. Deriving them from Nix options was rejected: those do not show services that a target or a package starts, and PostgreSQL and fail2ban were missing. A separate Alertmanager was rejected, because Grafana already routes and mutes alerts and also reads Loki. Push messages to a phone were put off: mail needs nothing new, but wakes nobody.

**Reopen if.** Something urgent is noticed too late because it only came by mail.
