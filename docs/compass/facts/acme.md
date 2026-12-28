# ACME

## acme-reissue-and-limits

NixOS hashes lego flags, key type, server and account into each certificate's state directory. Changing any of those in `modules/nixos/acme` triggers immediate reissuance of every certificate on every host, sharing Let's Encrypt's weekly duplicate-certificate rate limit of five across hosts that serve the same domain.

- Context: 2026-12-27; nixpkgs 26.11 `nixos/modules/security/acme/default.nix`, lego 5
- Evidence: `hashData` in `acme/default.nix:238`; commit `586c89a7` triggered fleet-wide reissuance on 2026-12-20 and `miliastra` hit the Let's Encrypt limit on lumine
