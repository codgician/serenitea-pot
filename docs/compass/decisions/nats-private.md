---
date: 2026-12-27
facts: [networkd-online-before-lan-address]
---

# nats-private

**Choice.** NATS runs only on paimon and is reached over the internal network, never from the internet. It carries commands for remote terminals, so exposing it is too great a risk. On paimon it binds to `0.0.0.0` and relies on the firewall rather than binding to the LAN address, because `network-online.target` completes before the LAN address is assigned.

**Cost & rejected.** Terminals can be controlled only from the internal network.
