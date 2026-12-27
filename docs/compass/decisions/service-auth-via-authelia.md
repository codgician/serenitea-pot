---
date: 2026-12-27
principles: [upstream-first]
facts: [gns3-console-ws-unauthenticated]
---

# service-auth-via-authelia

**Choice.** Public web services integrate with Authelia using OIDC whenever the application supports it natively, without layering forward-auth in front of OIDC (which breaks native clients and API tokens). Services that lack OIDC—or whose built-in authentication leaves endpoints unprotected, such as GNS3 Server 2.2's unauthenticated `/console/ws`—bind only to loopback (`127.0.0.1` or a Unix socket) and sit behind nginx Authelia forward-auth (`authelia.users` / `authelia.groups` / `authelia.anyone`) with two-factor authentication.

**Cost & rejected.** Services without OIDC rely on browser cookies at the proxy layer, so non-browser API callers cannot authenticate directly without separate handling (e.g. `dsh-login-handoff`). Exposing unauthenticated or weakly authenticated backends on LAN interfaces, or wrapping OIDC-capable services in forward-auth, was rejected.
