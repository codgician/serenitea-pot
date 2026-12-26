---
date: 2026-12-26
principles: [values-near-their-cause]
---

# host-declared-secrets

**Choice.** A host's configuration declares the secrets it uses, and the recipients of each file follow from that. There is no central list of which host may read what. Moving a service then takes one change, and a host gets only the secrets it needs.

**Cost & rejected.** Files must be encrypted again when a service moves to another host. The rescue image is an exception: it can start as any host, so its secrets are encrypted to all of them and listed explicitly.
