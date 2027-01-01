---
date: 2026-12-29
principles: [low-mental-load, upstream-first, values-near-their-cause]
---

# nginx-logs-omit-secrets

**Choice.** Every host's nginx access log omits query parameters from both the request target and `Referer`, and masks the remainder of any path starting with a site's `secretPaths` prefixes as `***` in both fields (as well as in paimon's GeoIP JSON access log). Sites whose URLs carry credentials in query strings (`secretQuery`) or paths (`secretPaths`) raise their virtual host's `error_log` threshold to `crit`, because nginx writes the whole URL there when an upstream fails and cannot mask it, and `dsh-web`'s startup wrapper strips `?token=` before echoing its launch URL to the journal so `dsh-web` can keep normal access logging enabled.

**Cost & rejected.** Query parameters are absent from nginx access logs during troubleshooting, and sites with URL credentials do not record upstream failure reasons in nginx's error log (`502` and `504` status codes remain in access logs). Disabling `access_log` per site was rejected because it hid traffic and had to be remembered for each new service (missing BlueBubbles, Home Assistant and Jellyfin); piping `error_log` through a custom syslog filter service was rejected to avoid maintaining an extra daemon.

**Reopen if.** nginx gains native `error_log` redaction or format templates, or we replace nginx with a reverse proxy that redacts error logs natively.
