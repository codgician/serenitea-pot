# systemd

## systemd-requires-cancels-start

When a unit has `Requires=` and `After=` on another whose first start fails, systemd cancels its start. `Restart=` does not help, because the unit never ran: it stays inactive after the other has recovered, and `systemctl --failed` does not list it. With `Wants=` it starts as soon as the attempt of the other has ended, whatever the result.

- Context: 2026-12-28; systemd 262
- Evidence: on paimon nginx failed at 05:27:24 and ran at 05:27:34, while `prometheus-nginx-exporter`, with `Requires=nginx.service` and `Restart=always`, was still `inactive (dead)` hours later; test units whose dependency failed once behaved the same with `Requires=` and ran with `Wants=`
