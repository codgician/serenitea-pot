# lego

## lego-killed-leaves-challenge

When lego is killed mid-challenge during a DNS-01 renewal, its `_acme-challenge` TXT records stay in Cloudflare. Retries can fail with duplicate-record errors (`81058`), and accumulated records eventually hit Cloudflare's per-name limit (`83011`) or cause Let's Encrypt to pause issuance for the domain until manually unpaused.

- Context: 2026-12-20; lego with Cloudflare DNS-01 on nahida and paimon
- Evidence: error `81058` on 2026-10-01 after a killed unit; error `83011` on 2026-12-20 with 416 leftover `_acme-challenge` TXT records deleted across affected domains
