# systemd-networkd

## networkd-online-before-lan-address

On paimon, `systemd-networkd-wait-online` runs with `--any`, so `network-online.target` is reached as soon as the management port comes up, while the LAN VF address (`192.168.0.22`) can arrive more than ten seconds later. Any service binding directly to that IP fails at boot and exhausts its restart limit.

- Context: 2026-12-27; NixOS 26.11 systemd-networkd on paimon
- Evidence: on 2026-10-28 `network-online.target` completed at 04:54:13, NATS failed five binds by 04:54:15, and `192.168.0.22` arrived at 04:54:29
- Probe: `systemctl cat systemd-networkd-wait-online | grep -- --any`
