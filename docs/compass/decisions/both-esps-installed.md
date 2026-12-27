---
date: 2026-12-27
facts: [nixos-upgrade-boot-skips-activation]
---

# both-esps-installed

**Choice.** Mirrored-ESP hosts (paimon, fischl) install lanzaboote directly to both ESPs via `boot.lanzaboote.extraEfiSysMountPoints = [ "/boot-1" ]` instead of copying `/boot-0` to `/boot-1` in an activation script. Auto-upgrade runs `nixos-rebuild boot` before rebooting, which skips activation scripts and would otherwise leave `/boot-1` one generation behind whenever firmware boots from it.

**Cost & rejected.** Every rebuild signs and installs boot entries twice, and `lzbt` does not check whether `/boot-1` is mounted (mitigated by `neededForBoot = true` without `nofail`). Copying with an `rsync-esp` activation script was rejected after it caused paimon to boot stale generations after automatic upgrades.
