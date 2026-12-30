# Ambrosia

## ambrosia-sip-flags

Ambrosia, the firmware of an arm64 macOS guest, starts only the installed macOS and not its Recovery, the only place where `csrutil` can change SIP. Instead it hands the kernel the SIP flags in `CsrActiveConfig` of its own configuration at every start, and changes nothing on the disk. `csrutil status` goes by the disk and still says `enabled`, which also misleads programs that ask it, such as BlueBubbles.

- Context: 2026-12-28; Ambrosia 0.1.5, macOS 27.3.1
- Evidence: Ambrosia's README and `docs/configuration.md`; with `CsrActiveConfig` set to 2, 4 and 6 the kernel reported just these flags, with 2 also after macOS had restarted itself, while `csrutil status` always said `enabled`
- Probe: `/usr/bin/perl -e '$b = "\0" x 4; syscall(483, 1, $b, 4); printf "%#x\n", unpack("L", $b)'` in the guest prints the flags that the kernel has

## ambrosia-fast-counter

Where the machine's timer runs faster than 24 MHz, Ambrosia changes macOS's kernel in memory before it starts. Each place where the kernel reads or sets the timer then converts between the two rates, and programs are told to ask the kernel for the time instead of reading the timer. The change needs spare room in the kernel's code. A kernel that lacks it, or that Ambrosia does not recognize, starts unchanged, and only the firmware's log on the serial port says so.

- Context: 2026-12-30; Ambrosia 0.1.7, macOS 27.3.1 under KVM on sandrone, whose timer runs at 1 GHz
- Evidence: [Ambrosia's docs](https://github.com/steelbrain/ambrosia/blob/v0.1.7/docs/boot-process.md#a-counter-faster-than-a-macs), which name no test under KVM; on copies of a guest a tone of 20 s came out whole, at its pitch and in 20.02 s, High Performance screen sharing with sound was held for five minutes, and in three runs of 20 s with a starved virtual CPU the kernel did not panic; a system call took 0.49 µs, reading the time 0.41 µs; its code for the change also accepts the kernels of both betas of 27.4, 26D5036g and 26D5036l
- Probe: `sysctl hw.tbfrequency` in the guest prints 24000000, or the timer's own rate where the kernel was left unchanged
