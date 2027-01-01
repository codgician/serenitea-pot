---
date: 2026-12-28
principles: [values-near-their-cause]
depends: [macos-on-libvirt, raiden-ei-always-on]
supersedes: [raiden-ei-bluebubbles-private-api]
---

# raiden-ei-partial-sip

**Choice.** raiden-ei gives up library validation and two parts of System Integrity Protection (SIP), the least with which BlueBubbles can use its Private API: root may change protected files and attach to any process. With only one of the two, macOS 27 refused BlueBubbles' helper. The rest of SIP stays on, so kernel extensions, firmware variables and the sealed system volume are still protected. raiden-ei's own configuration turns off library validation, and `raiden-ei.plist`, with which its firmware boots, turns off the two parts of SIP. `csrutil` cannot do that here, because the firmware does not start Recovery, and `csrutil status` still says `enabled`. No other Mac does either.

**Cost & rejected.** The machine is signed in to an Apple Account and always reachable, and whoever becomes root on it can now reach into the system's own programs. Without the Private API BlueBubbles needs none of this, but it only sends and receives ordinary messages. Turning off all of SIP, as BlueBubbles asks for, would gain nothing more. Taking the settings out of the configuration restores SIP at the next start, but not library validation: that preference has to be set to false or deleted.

**Reopen if.** BlueBubbles leaves raiden-ei, or its Private API works with one of these protections turned on, or needs more of them off.
