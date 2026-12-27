---
date: 2026-12-27
---

# state-versions-follow-release

**Choice.** All hosts advance `system.stateVersion`, `home.stateVersion` and nix-darwin `stateVersion` to match each new release rather than staying frozen at their original install version. Service modules do not pin old major versions to dodge release defaults—PostgreSQL (`package = null`) follows `system.stateVersion`. Before bumping, every changed default is audited, affected data (such as PostgreSQL clusters via `upgrade-pg-cluster`) is migrated, and the new configuration is pushed to `main` before the next nightly auto-upgrade so hosts are not rolled back.

**Cost & rejected.** Release upgrades require checking stateVersion migrations and running `upgrade-pg-cluster` on database hosts before switching. Leaving `stateVersion` frozen forever or pinning `postgresql_17` in the module was rejected.
