# macOS

## macos-guest-upgrade

An arm64 macOS guest cannot upgrade its own system. `reims-ctl upgrade` does it from outside while the guest is off: it writes the new macOS around the guest's data. A macOS boots only with patches that were made for it. The upgrade writes new ones to `config.cpio`, beside the disk.

- Context: 2026-12-27; reims-ctl 739e76a3 and 90f89769, libvirt 12.8.0
- Evidence: copies of guests with macOS 15.6.1 and 27.3 started under libvirt with 27.3.1 and all test files after the upgrade; with the patches of 15.6.1 the upgraded one did not start. reims-ctl fbc266bd has no such command yet
