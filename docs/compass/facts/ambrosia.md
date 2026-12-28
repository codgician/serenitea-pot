# Ambrosia

## ambrosia-sip-flags

Ambrosia, the firmware of an arm64 macOS guest, starts only the installed macOS and not its Recovery, the only place where `csrutil` can change SIP. Instead it hands the kernel the SIP flags in `CsrActiveConfig` of its own configuration at every start, and changes nothing on the disk. `csrutil status` goes by the disk and still says `enabled`, which also misleads programs that ask it, such as BlueBubbles.

- Context: 2026-12-28; Ambrosia 0.1.5, macOS 27.3.1
- Evidence: Ambrosia's README and `docs/configuration.md`; with `CsrActiveConfig` set to 2, 4 and 6 the kernel reported just these flags, with 2 also after macOS had restarted itself, while `csrutil status` always said `enabled`
- Probe: `/usr/bin/perl -e '$b = "\0" x 4; syscall(483, 1, $b, 4); printf "%#x\n", unpack("L", $b)'` in the guest prints the flags that the kernel has
