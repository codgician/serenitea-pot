# Principles

## values-near-their-cause

A value lives next to what decides it. Ask what would make it change.

- The software, or the fixed way this fleet runs it: its module (port, public name, who may access it, its database).
- The machine, at install time or because of its hardware: that host's files (disks, ESP, pools, boot loader, RAID, firmware, TPM, kernel).
- A decision about one machine: that host's files (what it runs, where its data lives, taste).
- The fleet as a whole: `lib/consts.nix`, nothing else.

A relation between two machines is configured on the machine that acts: "lumine proxies jellyfin to paimon" is lumine's configuration. A table of facts belongs to the module that consumes it, and is filled next to the code each fact is about.

- Boundary: Being read elsewhere is no reason to move a value. Every module is loaded on every host, so what a module declares is already visible everywhere.

## independent-hosts

Editing one host must never change another. Duplication is allowed: there are no roles, profiles or files shared between hosts. When in doubt, duplicate.

- Boundary: No host evaluates another, except that `hosts/nixos/paimon/lab.nix` uses nahida's system as a container root.

## consistent-desktop

Desktop machines give the same experience. When one machine has stricter needs, choose for it and let the others follow.

- Boundary: This covers NixOS desktops, not macOS or kiosks such as zibai. Settings for hardware such as a touchscreen apply only to machines that have it.

## upstream-first

Use upstream software as it is. Prefer options the software already offers and container images published by upstream over local patches, custom `.Containerfile` builds or activation scripts. Carry a local patch only when nothing else solves the problem.

- Boundary: Hardware that upstream does not support yet may need patches, as the kernels of odette and sandrone do.

## low-mental-load

Make wrong states impossible by structure—one source of truth, matched package sets, and derivation by tooling—rather than shifting maintenance onto the operator through assertions, manual second copies, or "keep in sync" comments.

- Boundary: Fall back to an assertion or explicit copy only when two places cannot read each other (for example Terraform and Nix, or another host when `independent-hosts` forbids cross-host evaluation), or when deriving one from the other would add more moving parts than the mistake it prevents.

## explicit-dependencies

When one part needs another, the configuration says so where tooling can read it: a service its database, a site its login, a host the service it uses on another host. A path, a name or an address on its own does not say it. How the other part is reached, what waits for it and what is checked when it is gone all follow from the declaration.

- Boundary: The side that needs something declares it, and only where something is derived from the declaration or checked against it. What nixpkgs already connects is not declared again.

## recover-or-report

A service gets over passing trouble by itself, and trouble that does not pass reaches the operator. Prefer a design that carries on after a reboot or a late dependency to one that needs someone to step in, and never trade a visible failure for a silent one.

- Boundary: Not at the price of lost data or wrong answers. Then a service stops instead of carrying on.

## dual-stack

Network rules, fixes and services work over IPv6 as well as over IPv4, even when IPv4 alone would do for today's clients.

- Boundary: Where a device or a service does not support IPv6 itself.
