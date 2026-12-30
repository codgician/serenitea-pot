---
date: 2026-12-27
facts: [libvirt-dead-qemu, panthor-timeout-beside-short-programs]
depends: [macos-on-libvirt]
---

# raiden-ei-always-on

**Choice.** raiden-ei runs services that other devices reach at any time, such as BlueBubbles. It starts with sandrone, neither of the two ever sleeps, and a crash of the machine starts it again. A machine that was shut down on purpose stays off.

**Cost & rejected.** sandrone cannot be suspended by hand either. After five crashes within ten minutes the machine stays off until someone starts it, because a machine that cannot run would otherwise restart forever. A GPU job that times out is not a crash: macOS runs on with a picture that stands still, and nothing starts it again. A window of its own on the desktop would show macOS more smoothly than VNC, but it exists only while someone is logged in to sandrone.

**Reopen if.** Nothing on raiden-ei has to be reachable all the time any more.
