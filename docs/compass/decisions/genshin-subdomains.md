---
date: 2026-12-27
---

# genshin-subdomains

**Choice.** Public service subdomains under `lib.codgician.zone` prefer Genshin Impact lore terms tied to the service's role (e.g., `akasha`, `dendro`, `lumenstone`, `leyline`, `dragonspine`, `miliastra`, `moongazer`, `simulanka`, `vanarana`, `euthymia`) rather than raw software names, matching the host naming convention in `docs/naming-convention.md`. Generic or protocol-expected names (`auth`, `cache`, `git`, `matrix`, `turn`, `books`, `fin`, `amt`, `hass`, `bubbles`, `saw`, `voice`) remain explicit exceptions for protocol clarity, shared conventions, or existing links.

**Cost & rejected.** Readers must check service modules or `docs/naming-convention.md` to map a subdomain to its service. Using software names for new services was rejected (e.g. `pve` was renamed to `simulanka`, `gns3` to `miliastra`) because renaming later forces certificate reissuance and DNS/OIDC updates.
