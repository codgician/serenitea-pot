# GNS3

## gns3-console-ws-unauthenticated

GNS3 Server 2.2 exempts device console WebSocket routes (`/console/ws` and `/console/auto_start_console`) from HTTP Basic Auth even when `auth.enable = true` is configured, leaving guest consoles open to anyone who can reach the HTTP port directly.

- Context: 2026-08-29; GNS3 Server 2.2.x in nixpkgs
- Evidence: observed in `gns3-server` WebSocket route decorators during `01a0f56b`, where `allow_unauthenticated` bypasses Basic Auth on console endpoints
