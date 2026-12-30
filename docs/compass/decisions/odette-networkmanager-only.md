---
date: 2026-12-30
facts: [networkmanager-profiles-after-start]
---

# odette-networkmanager-only

**Choice.** NetworkManager manages all networks of odette, also the Thunderbolt link to jahoda that comes and goes with the dock. It already manages Wi-Fi and the wired network there. systemd-networkd stays off.

**Cost & rejected.** jahoda manages its end of the link with networkd, so the two ends are configured in different ways. networkd would know the link before it appears, while NetworkManager has to be kept from giving it an automatic profile. It lost because it would be a second network manager for one cable, and because the sing-box module has settings for networkd that would then apply to the tunnel of odette and change how names are resolved.

**Reopen if.** odette needs networkd for something else, or the link does not come up by itself when the dock is connected.
