---
date: 2026-12-27
principles: [values-near-their-cause, low-mental-load]
---

# host-declared-secrets

**Choice.** A host's configuration declares the secrets it uses through native sops-nix options, and each file's recipients follow from that. Each secret is one file under `secrets/files/` edited by name (`nix run .#secrets -- edit <name>`), templates live in the service module that consumes them, and operator-only files are listed under `operatorOnly` so orphaned secrets from removed services are still caught. Home Manager modules declare their own secrets and templates and bridge them to the system's sops-nix, which decrypts them with the host SSH key.

**Cost & rejected.** Moving a service requires rekeying its files, and creating or rekeying evaluates every host. Grouping secrets into per-trust-domain YAML files edited with plain `sops` was rejected because the operator would have to remember which file holds what. Using sops-nix's own Home Manager module was rejected because it runs as the user without access to the host SSH key, which would require a second private key per machine and leave the rescue image unable to decrypt user secrets. The rescue image is an exception: it can take the identity of any host, so its secrets are encrypted to all of them and listed explicitly.
