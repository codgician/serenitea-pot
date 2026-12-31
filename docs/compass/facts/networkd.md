# systemd-networkd

## networkd-online-before-lan-address

On paimon, `systemd-networkd-wait-online` runs with `--any`, so `network-online.target` is reached as soon as the management port comes up, while the LAN VF address (`192.168.0.22`) can arrive more than ten seconds later. Any service binding directly to that IP fails at boot and exhausts its restart limit.

- Context: 2026-12-27; NixOS 26.11 systemd-networkd on paimon
- Evidence: on 2026-10-28 `network-online.target` completed at 04:54:13, NATS failed five binds by 04:54:15, and `192.168.0.22` arrived at 04:54:29
- Probe: `systemctl cat systemd-networkd-wait-online | grep -- --any`

## networkd-mdns-off-by-default

systemd-resolved speaks mDNS on a link only if both its own setting and the link's allow it. networkd turns it off on every link it configures whose `.network` file does not set `MulticastDNS=`. On links it does not manage, it stays on.

- Context: 2026-12-31; systemd 262 on NixOS 26.11
- Evidence: [systemd.network(5)](https://www.freedesktop.org/software/systemd/man/latest/systemd.network.html); with resolved's own setting on, the LAN links of paimon, nahida and fischl, whose `.network` files did not set it, were at `no` and their `.local` names did not resolve, while `podman0` on paimon was at `yes`
- Probe: `resolvectl mdns`
