---
date: 2026-12-27
principles: [upstream-first]
depends: [service-auth-via-authelia]
facts: [dsh-launch-token]
---

# dsh-login-handoff

**Choice.** Authenticated `codgician` two-factor Authelia sessions enter `dsh-web` without a second manual login: nginx intercepts dsh's 401 (`onUpstreamUnauthorized`) and serves the process's current launch link only to requests Authelia already authorized. dsh keeps its own token authentication on loopback so local processes cannot connect unauthenticated, and runs as a Home Manager user service so it inherits `NIX_LD`, `NIX_PATH` and the user session bus.

**Cost & rejected.** Authelia alone gates shell access as `codgi` on nahida. Patching dsh to disable auth or requiring manual SSH to fetch a launch URL was rejected.

**Reopen if.** dsh supports trusted reverse-proxy authentication natively or via an official auth-provider plugin.
