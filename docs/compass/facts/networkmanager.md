# NetworkManager

## networkmanager-profiles-after-start

NixOS loads the profiles in `networking.networkmanager.ensureProfiles` only after NetworkManager has started. By then NetworkManager has given each wired interface without a profile an automatic one, and a profile that is loaded later does not take the interface over.

- Context: 2026-12-26; NixOS 26.11, NetworkManager 1.58.1
- Evidence: in a container with sandrone's configuration, `enp49s0` connected on its own and the bridge had no port; with `no-auto-default` for `enp49s0` it joined the bridge at every start
