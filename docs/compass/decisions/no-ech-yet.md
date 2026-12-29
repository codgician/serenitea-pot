---
date: 2026-12-29
principles: [low-mental-load]
---

# no-ech-yet

**Choice.** Do not enable Encrypted Client Hello (ECH) on the public entry proxy (`lumine`) or mainland server (`xianyun`).

**Cost & rejected.** Network observers can still see which subdomain under `codgician.me` a client connects to. Enabling ECH on `lumine` was rejected because the outer SNI remains `lumine.codgician.me` (and the server IP already identifies the host), Safari, iOS and most CLI clients do not use ECH, and manual key rotation plus split-horizon LAN DNS add operational failure modes for minimal privacy gain. Using the ICP-filed `codgi.cn` as an ECH outer name on `xianyun` was rejected because public DNS still reveals unfiled domains pointing to mainland IPs and puts `codgi.cn`'s filing at risk.

**Reopen if.** Safari, iOS and common CLI tools enable ECH by default and hiding specific `codgician.me` subdomains on untrusted networks outweighs key-rotation maintenance.
