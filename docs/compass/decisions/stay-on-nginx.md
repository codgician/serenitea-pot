---
date: 2026-12-29
principles: [low-mental-load]
depends: [nginx-logs-omit-secrets]
---

# stay-on-nginx

**Choice.** Keep nginx as the fleet's reverse proxy rather than migrating to Caddy.

**Cost & rejected.** Per-site Prometheus metrics continue to come from parsing access logs instead of built-in counters, and nginx cannot redact URLs inside `error_log` entries without raising a site's severity threshold. Migrating to Caddy was rejected because Caddy also logs full request URIs and custom credential headers (`X-Api-Key`, `PRIVATE-TOKEN`) unless explicitly filtered, our nginx build (`1.31.11` with OpenSSL `4.1.1`) already negotiates `X25519MLKEM768` post-quantum key exchange and supports ECH, and rewriting the shared module, GeoIP enrichment, `dsh-web` login handoff and raw location snippets is not justified when observability gaps can be closed by shipping nginx logs.

**Reopen if.** We need automated ECH key rotation and DNS publication, or `modules/nixos/services/nginx` requires a ground-up rewrite anyway.
