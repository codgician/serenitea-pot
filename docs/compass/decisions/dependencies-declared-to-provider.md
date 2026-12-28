---
date: 2026-12-28
principles: [explicit-dependencies, low-mental-load]
facts: [nixos-postgresql-target, nginx-resolves-names-at-start, nixpkgs-contracts-draft]
depends: [dependencies-retry-at-runtime]
---

# dependencies-declared-to-provider

**Choice.** What a module needs from another service is declared once, in an option of the module that provides it, and the rest is derived there.

- A PostgreSQL database or a Redis server names its `units`, the services that connect to it. The provider derives the database, the access and the start order, and the consumer reads the socket from `result`. `units` has no default: Nix cannot see a dependency in a path such as `/run/postgresql`, so leaving it out has to fail at evaluation.
- A site's `authelia` policy says that it needs the portal. A host that has an upstream for the portal's site asks that directly, so it never depends on a public name that leads back to itself. Any other host looks the name up while nginx runs.
- The address of a service is read from its module, not typed again.

`request` and `result` follow the contracts proposed for nixpkgs, to make a later move cheap, but we do not import their framework.

**Cost & rejected.** An assertion has to catch misspelled units, because the type of `units` cannot read the list of services it adds to. Services that nixpkgs already connects, such as GitLab, stay outside, and so do Home Manager modules, which also run on macOS and cannot read NixOS options there. Writing `after` by hand in each module was rejected: two of three modules forgot it. A reminder in `AGENTS.md` can be forgotten as well. Contracts as proposed solve the choice between providers, of which we have one each, and not the start order.

**Reopen if.** Contracts are part of the nixpkgs release we use, and we need a second provider for the same kind of resource.
