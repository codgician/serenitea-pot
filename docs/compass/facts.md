# Facts

## nixos-container-resolv-conf

A declarative NixOS container copies the host's `/etc/resolv.conf` at startup and ignores its own `networking.nameservers`, even with a private network. `networking.useHostResolvConf = false` turns the copying off.

- Context: 2026-12-26; NixOS declarative containers
- Evidence: <https://github.com/NixOS/nixpkgs/issues/162686>, still open

## rtkit-realtime-limit

rtkit gives a process real-time scheduling only if its `RLIMIT_RTTIME` is at most 200 ms. When a real-time thread runs that long without sleeping, the kernel kills the process with SIGKILL and by default logs nothing. PipeWire and WirePlumber run audio filters in such threads, so a filter that keeps missing its deadline takes the whole process down.

- Context: 2026-12-26; rtkit 0.14, Linux 7.4.0, PipeWire 1.6.12, WirePlumber 0.5.21
- Evidence: a test program with rtkit's limits ran odette's speaker filter on a tone followed by silence and was killed by signal 9 after 1.24 s; the same filter without subnormal values survived
- Probe: `busctl get-property org.freedesktop.RealtimeKit1 /org/freedesktop/RealtimeKit1 org.freedesktop.RealtimeKit1 RTTimeUSecMax`

## redrix-studio-style-mic

ChromeOS cancels noise on this laptop only while **Studio-style mic** is turned on in the call panel. The library `nc-ap-dlc` then processes the first microphone channel on the CPU, after WebRTC's echo cancellation. Without it CRAS logs `effect: NoEffects`, and such a recording says nothing about ChromeOS's noise cancellation. The noise reduction in the audio DSP is gone from this laptop.

- Context: 2026-12-28; HP Elite Dragonfly Chromebook (Redrix), ChromeOS 16905.24.0; CRAS source of release R154
- Evidence: a ChromeOS machine of the same model answered `IsStyleTransferSupported` with true and had `nc-ap-dlc` installed, and had logged `effect: NoEffects` while recording on 2026-09-11; `cras/server/processor/src/lib.rs` in chromiumos/third_party/adhd; https://chromium-review.googlesource.com/c/chromiumos/overlays/board-overlays/+/8228128
- Probe: `dbus-send --system --print-reply --dest=org.chromium.cras /org/chromium/cras org.chromium.cras.Control.IsStyleTransferSupported` on ChromeOS

## redrix-amplifier-safe-gain

When the firmware holds no factory calibration for the MAX98390 speaker amplifiers, ChromeOS runs them in safe mode: all four `Digital Volume` controls at 138 (-11 dB) instead of 153 and 155. odette has no such calibration.

- Context: 2026-09-11; HP Elite Dragonfly Chromebook (Redrix), ChromeOS 16805.10.0
- Evidence: a ChromeOS machine of the same model logged `boot_time_calibration failed` and `set_safe_mode: true` with all four controls at 138; odette logged `failed to find key in VPD: dsm_calib_r0_0` on 2026-09-08

## odette-battery-power-loss

A high processor load on battery can cut all power to odette, including its embedded controller. The cause is unknown. Limiting the processor to 35 W on battery is a precaution; it is not proven to prevent the power loss.

- Context: 2026-09-25; HP Elite Dragonfly Chromebook, battery at 87%, processor limits of 15 W sustained and 55 W short-term
- Evidence: in a load test on four threads the machine lost power about 2.5 s after the battery current passed 8.9 A; the last sample showed 70 W from the battery and 49 W for the processor

## sky1-gpt-missed-event

The GPT timer of the CIX Sky1 processor fires only when its counter equals the programmed value, so a deadline that passes while it is being written never fires. Linux relies on this timer to wake processors from deep idle. One missed deadline leaves every processor waiting and hangs the machine.

- Context: 2026-10-30; Radxa Orion O6, CIX's GPT driver on Linux 6.18
- Evidence: commit 23909b62 traces RCU stalls and hard lockups to it; with `sky1-gpt-broadcast.patch`, Linux 7.3 boots and every processor reaches the deepest idle state (commit e9215c66)

## sky1-optee-efi-deadlock

On CIX Sky1, OP-TEE serves the EFI variables, so the firmware's EFI runtime code and the Linux OP-TEE driver are two separate clients of it. When calls from both overlap, OP-TEE can send a wake-up to the wrong client. The other call, such as a firmware TPM command, then waits forever.

- Context: 2026-11-03; Radxa Orion O6
- Evidence: commit 5fdd2107; under combined random number, TPM and EFI variable load the unpatched kernel hung within a minute, and with `efi-optee-serialize.patch` it ran for 30 minutes

## sky1-firmware-power-rails

The CIX Sky1 firmware turns on the power that booting needs, including that of the root SSD, before Linux starts. The Linux GPIO and regulator drivers reset those outputs when they load, which cuts power to the mounted SSD.

- Context: 2026-07-27; Radxa Orion O6 booted with ACPI
- Evidence: the header of `acpi-power-state.patch` describes the SSD failing at its next command; no log was kept

## panthor-reclaim-stall

When memory is short, Linux's panthor driver can stop the work of every program on the GPU for minutes. A program that allocates GPU memory then waits for the GPU jobs of other programs, while the driver's scheduler, which those jobs need, waits for a lock that the program holds. It happens only with swap on, because the driver reclaims no GPU memory without it.

- Context: 2026-12-28; Linux 7.3.11 on a Mali-G720; the code came with Linux 7.2 and is the same in mainline of 2026-12-27
- Evidence: seen on sandrone on 2026-12-26, 2026-12-27 and 2026-12-28, for 208 seconds the second time and ten minutes the third; the header of `panthor-reclaim-stall.patch` has the lock order and the kernel's report
- Probe: `git log -S'dma_resv_wait_timeout' -- drivers/gpu/drm/panthor/panthor_gem.c` in a Linux tree shows whether upstream still waits there

## sky1-usbdp-phy-blank-screen

Loading `phy_cix_usbdp` without the display driver resets a circuit that also drives a DisplayPort output. The screen then stays blank although Linux keeps booting, so the module must not be loaded in initrd on its own.

- Context: 2026-10-31; Radxa Orion O6, Linux 6.18
- Evidence: seen when an earlier initrd of sandrone loaded it, as noted in commit 8a434d3f

## zig-0-16-clang-23

On macOS, clang 23 refuses to compile the C code that zig 0.16 bootstraps from: it passes `uintptr_t *` where `uint64_t *` is expected, which is now an error. nixpkgs-unstable builds with clang 23 since December 2026, so its zig 0.16 fails on macOS. The stable nixpkgs still builds the same version, and zig 0.17 is not affected.

- Context: 2026-12-26; zig 0.16.0 on aarch64-darwin, nixpkgs-unstable cdaea047fcab
- Evidence: <https://hydra.nixos.org/build/358386957> failed, the first failure since clang moved from 21 to 23
- Probe: open <https://hydra.nixos.org/job/nixpkgs/unstable/zig_0_16.aarch64-darwin> and see whether the latest build succeeded

## seppia-kv-format-fallback

Without an explicit KV cache format, Seppia picks one that fits the free GPU memory at startup and only names it in its log. On an empty 48 GB card it picks `fp8` for Muse Glimmer 1.5 30B; with the card mostly in use it drops to 4 bits at 512K tokens and to 2 bits at 1M. With `--quant kv=fp8` it refuses to start instead.

- Context: 2026-12-26; Seppia 0.8.5, RTX 4090 D 48 GB, Muse Glimmer 1.5 30B NVFP4
- Evidence: `seppia serve --gpu-plan` with 1M tokens on a busy card reported `kv_format=seal2` as feasible, and `INFEASIBLE (insufficient VRAM …)` once `fp8` was explicit
- Probe: `seppia serve <model> --ctx 1048576 --gpu-plan` while another process holds most of the GPU memory

## litellm-hosted-vllm-window

For a `hosted_vllm` model without `max_input_tokens`, LiteLLM asks the server for its context length and advertises that. It reports images, tools and reasoning as unsupported unless the model's configuration declares them. Clients that discover models through LiteLLM, such as omp, take both from there.

- Context: 2026-12-26; LiteLLM container on lumine, Seppia 0.8.5 as the server
- Evidence: `/v1/model/info` showed 1048576 tokens and omp listed the model without images; after declaring the limits and capabilities it showed 524288 tokens with images
- Probe: `omp models` lists the window and capabilities of every model

## seppia-metric-meanings

Several metrics of Seppia do not mean what their names suggest. The token counters, including those of the prefix cache, grow only when a request finishes, by its whole size, and the prompt counter includes cached tokens. The counts of `seppia_ttft_seconds` and `seppia_itl_seconds` grow with every token sent, and their sum equals the generated tokens whenever nothing runs. Tokens accepted in the same round arrive together, so more than half of the inter-token times are almost zero and their percentiles say little. For GPU memory, `seppia_kv_cache_usage_ratio` is the length of one session relative to the context limit, while the matching bytes are the memory set aside; neither says how full the cache is. `seppia_live_prefill_tok_s` reads far too high when prompts are short.

- Context: 2026-12-26; Seppia 0.8.5 with Muse Glimmer 1.5 30B
- Evidence: `src/serve/metrics.cpp`, `src/serve/chat.cpp` and `src/engine/loop.cpp` at v0.8.5; the live prompt speed read 42,300 tokens per second while the log showed only prompts of about 1,000 uncached tokens that took seconds
- Probe: while no request runs, `seppia_ttft_seconds_count + seppia_itl_seconds_count` equals `seppia_tokens_generated_total`

## seppia-cache-stalls

When a session loses its place on the GPU, Seppia copies its whole cache to RAM, about 0.7 GiB per 100,000 tokens. It does so on almost every turn and keeps the older copies of the same session until they are the least recently used, so several agents fill any limit within minutes. With `--kv-disk`, each copy that goes into the full RAM first writes an old one to disk, and no session makes progress until that is done, for about 1 s per GiB. Eight agents with 50,000 tokens each and short replies finished 46 turns per minute with the disk cache and 70 without it. RAM is allocated in the same way, in steps of 64 MiB that take 30 to 280 ms on a host with fragmented memory, until the limit is reached. A session without a copy is read again, which takes 30 s for 100,000 tokens.

- Context: 2026-12-28; Seppia 0.8.5 and 0.8.6, RTX 4090 D 48 GB, disk cache on a mirror of two NVMe disks
- Evidence: uprobes on the release binaries while eight sessions took turns on paimon; <https://github.com/sfumato-ai/seppia/issues/684>

## glimmer-engine-speed

On the same card with the same prompts, engines for Muse Glimmer 1.5 30B differ several times in speed. With 1, 4 and 8 streams of short coding prompts, Seppia with the NVFP4 weights writes about 200, 280 and 320 tokens per second, vLLM with the same weights 200, 690 and 1,010, NInfer with INT4 210, 640 and 1,060, and QEngine with INT4 355, 990 and 1,460. When four or eight agents take turns on histories of 20,000 to 90,000 tokens, Seppia finishes 19 to 25 turns per minute, vLLM 58 and 73, NInfer 60 to 77, and QEngine 125 to 150. Larger prompt chunks (`--itl-target-ms 300`) together with 16 restore points (`--checkpoint-slots 16`) raise Seppia from 25 turns to between 32 and 37 with four agents and halve its slowest first tokens. With eight agents they bring no speed and double the slowest first tokens to 24 to 30 seconds. Neither setting helps on its own. Version 0.8.6 is no faster, and with eight streams Seppia gains nothing from drafts: it stays near 320 tokens per second with and without them. Upstream's own figures for this model flatten as well: 317, 344 and 475 with 1, 4 and 8 streams on an RTX PRO 6000. A power limit of 425 W instead of 350 W changes QEngine's speed by at most 3 %.

- Context: 2026-12-28; RTX 4090 D 48 GB at 350 W; Seppia 0.8.5 and 0.8.6, vLLM nightly 20a55dfe, NInfer image of 2026-12-21, QEngine 2.7.0; speculative decoding on in each, refusals removed in each
- Evidence: a benchmark on paimon with fixed histories; two runs with and without the tuning of Seppia, which differed by up to a quarter; the README of <https://github.com/sfumato-ai/seppia> for upstream's figures

## glimmer-engine-quality

For Muse Glimmer 1.5 30B, Seppia with the NVFP4 weights and QEngine with INT4 answer single questions equally well, including research mathematics, hard programming contests and questions about long texts. In long agent runs Seppia is probably slightly better. Of 83 bugs in open-source projects, with at most 80 turns each, it fixed 65 and 61 in two rounds. QEngine fixed 59, 56 and 57, or 59 and 61 without the removal of refusals. vLLM fixed 56 with the very weights that Seppia uses, so INT4 does not explain the difference, and its cause is unknown. Prompts, sampling and the prefix cache of QEngine are ruled out. Rounds of the same setup differ by several bugs, so a single one cannot rank two engines. The reasoning effort matters more than the engine: with at most 200 turns, QEngine fixed 48 at `medium`, 59 at `high`, and 64 and 59 at `xhigh`.

- Context: 2026-12-27; RTX 4090 D 48 GB; Seppia 0.8.5, QEngine 2.7.0, vLLM nightly 20a55dfe; effort `high` and refusals removed in each unless noted
- Evidence: tasks of SWE-bench Verified in an agent loop on paimon, judged by the tests of each project; the lead of Seppia's two rounds over QEngine's three, or over vLLM's one, would arise by chance in 2 % of cases, that of its second round alone in 26 %; 329 questions from AIME, HMMT, arXivMath, LiveCodeBench and LongBench v2, of which Seppia answered 253 and QEngine 268, or 251 and 249 without the answers that a length limit cut short

## vllm-muse-no-constraints

vLLM does not constrain the output of Muse models. It treats a `tool_choice` of `required` or of a named tool like `auto`, and ignores a JSON schema in `response_format`, without an error in either case. Seppia and QEngine enforce both.

- Context: 2026-12-27; vLLM nightly 20a55dfe with the `muse` parsers, Muse Glimmer 1.5 30B
- Evidence: plain text came back for all three request types; <https://github.com/vllm-project/vllm/issues/75779> and <https://github.com/vllm-project/vllm/pull/77307> are open

## libvirt-vmapple-no-pci

libvirt takes QEMU's `vmapple` machine for one without a PCI bus and refuses PCI devices on it, although the machine has one. It accepts a device that is declared for virtio-mmio, and `<qemu:override>` can then turn that device into the PCI device that macOS needs.

- Context: 2026-12-26; libvirt 12.8.0, QEMU 11.2
- Evidence: without the overrides, defining raiden-ei failed with `XML error: No PCI buses available`; with them it boots with its disks, network and guest agent
- Probe: `virsh define` a domain with `machine="vmapple"` and a virtio disk without an address

## reims-vgpu-compile-process

QEMU's reims-vgpu GPU compiles large compute kernels in a separate process. libvirt's default seccomp sandbox does not let QEMU start one, and the application in the guest then gets an error instead of its kernel.

- Context: 2026-12-26; reims-vgpu fbc266bd, libvirt 12.8.0
- Evidence: with libvirt's `-sandbox on,…,spawn=deny`, a test kernel failed with `reims-vgpu-compile: Operation not permitted`; with the sandbox off, the process started

## libvirtd-kills-unreadable-guest

When libvirtd restarts, it takes over the guests that still run, and it kills one whose state it cannot read. QEMU's `vmapple` machine gives two drives the same device name, which libvirt does not accept. Our QEMU package has a patch for it.

- Context: 2026-12-27; libvirt 12.8.0, QEMU 11.2
- Evidence: after `systemctl restart libvirtd` the running raiden-ei was off, with `shutting down, reason=daemon` and `Duplicate block info` in the logs; with the patch it ran on through three restarts
- Probe: `systemctl restart libvirtd` while raiden-ei runs

## libvirt-dead-qemu

libvirt's `on_crash` covers only a guest that reports a panic. When QEMU itself dies, the guest stays off, and nothing but the `release` hook, with the reason `crashed`, tells of it.

- Context: 2026-12-27; libvirt 12.8.0
- Evidence: after `kill -9` of QEMU the domain was still `shut off (crashed)` 30 s later; with the hook a new QEMU ran after 1 to 5 s

## macos-24-mhz-timer

macOS takes for granted, in its kernel and in many of its libraries, that its timer counts at 24 MHz, whatever the firmware reports. Apple's own hypervisor gives every macOS guest such a timer. At 1 GHz every wait that macOS counts in ticks is about 42 times too short: Swift's sleeps end at once, no sound plays, High Performance screen sharing ends after a few seconds for want of its sound, and the kernel panics with "Debugger synch pending" when a CPU takes longer than 24 ms to stop.

Arm lets a hypervisor shift a guest's counter, but not scale it, and KVM of Linux 7.3 has no way to give a guest another rate than the host's.

- Context: 2026-12-27; macOS 27.3.1 on sandrone, whose timer runs at 1 GHz
- Evidence: with one virtual CPU starved while macOS recorded its threads, the kernel panicked after 1 s, and not in three runs of 15 s with the limit set to one second; Core Audio asks for real-time threads of 1200 ticks, 50 µs at 24 MHz, and the kernel refuses less than 50 µs, but with that limit lowered to 1200 ticks the audio stream started and the screen stayed shared; [Apple's macOS 15 release notes](https://developer.apple.com/documentation/macos-release-notes/macos-15-release-notes), entry 84639494, on the timer that guests get
- Probe: `sysctl hw.tbfrequency` in the guest shows the timer's frequency

## macos-sound-card

macOS plays no sound without an output device. This also holds for High Performance screen sharing, which sends the sound to the other Mac and needs no device itself. Any sound card will do, even one whose sound QEMU throws away.

- Context: 2026-12-28; macOS 27.3.1 in QEMU's `vmapple` machine, shared with macOS 27.3.1
- Evidence: without a sound card, `afplay` ended with `AudioQueueStart failed (-66680)` while the screen was shared; with `virtio-sound-pci` on QEMU's `none` backend, the other Mac played all 120 steps of a tone of 60 s in order and without a gap

## macos-missing-isb

macOS's kernel tests whether it can write to an address, and reads the CPU's answer without an `isb` in between. Apple's CPUs give the right answer even so, but a Cortex-A720 gives that of the test before. The kernel then copies a page in a way that does not allow for a page that is missing, and panics with "Kernel data abort". Finder ran into this whenever it copied a large application from a disk image.

- Context: 2026-12-27; macOS 27.3.1 on sandrone, whose Cortex-A520 cores are not affected
- Evidence: in a small guest on a Cortex-A720 more than 99.9 % of the answers were stale without the `isb`, and none with it; three copies of BlueBubbles in Finder ended in a panic; of ten with the `isb` none did, eight matched the original, and two, during which a second test used the same machine, did not finish
- Probe: once Apple has changed the code, the patch in `raiden-ei.plist` finds nothing, and the firmware writes `patch for com.apple.kernel: 0 replaced` to the serial port

## macos-guest-upgrade

An arm64 macOS guest cannot upgrade its own system. `reims-ctl upgrade` does it from outside while the guest is off: it writes the new macOS around the guest's data. A macOS boots only with patches that were made for it. The upgrade writes new ones to `config.cpio`, beside the disk.

- Context: 2026-12-27; reims-ctl 739e76a3 and 90f89769, libvirt 12.8.0
- Evidence: copies of guests with macOS 15.6.1 and 27.3 started under libvirt with 27.3.1 and all test files after the upgrade; with the patches of 15.6.1 the upgraded one did not start. reims-ctl fbc266bd has no such command yet

## macos-guest-disk-growth

When macOS grows its own APFS container, it moves structures inside it, and `reims-ctl upgrade` then refuses the disk for good. The disk has to grow while the guest is off, as part of an upgrade.

- Context: 2026-12-27; macOS 27.3.1, reims-ctl 739e76a3
- Evidence: after `diskutil apfs resizeContainer` the upgrade refused a copy of raiden-ei's disk with `a container laid out another way than reims-restore's`; a copy that a patched upgrade had grown from 100 GiB to 128 GB was accepted again

## macos-power-button-at-login

At the login window macOS ignores the power button, but it shuts down when QEMU's guest agent asks it to. It starts its agent only when the machine has the agent's channel.

- Context: 2026-12-26; arm64 macOS 27.3.1 on QEMU 11.2
- Evidence: 75 s after `virsh shutdown --mode acpi` raiden-ei was still running; `--mode agent` turned it off in 8 s

## networkmanager-profiles-after-start

NixOS loads the profiles in `networking.networkmanager.ensureProfiles` only after NetworkManager has started. By then NetworkManager has given each wired interface without a profile an automatic one, and a profile that is loaded later does not take the interface over.

- Context: 2026-12-26; NixOS 26.11, NetworkManager 1.58.1
- Evidence: in a container with sandrone's configuration, `enp49s0` connected on its own and the bridge had no port; with `no-auto-default` for `enp49s0` it joined the bridge at every start

## apple-account-vm-identity

Apple's account services ask a macOS guest for an identity that the Secure Enclave of the host Mac signs. On another host there is none, and signing in to an Apple Account fails. The services learn that they run in a guest from `kern.hv_vmm_present` and the machine's model.

- Context: 2026-12-26; arm64 macOS 27.3.1 on sandrone
- Evidence: an Apple Account signed in on raiden-ei only after both were hidden from the nine processes that `raiden-ei.plist` lists

## bluebubbles-private-api-injection

BlueBubbles sends reactions and uses other features of its Private API by injecting a helper into Messages, which it starts itself for that. BlueBubbles asks for System Integrity Protection (SIP) to be turned off altogether, but macOS 27 needs only this:

- A system preference turns off library validation.
- SIP lets programs attach to any process (flag `0x4`). Otherwise `amfid` ignores that preference.
- SIP lets protected files be changed (flag `0x2`). Otherwise macOS kills one of its own applications when another program starts it directly.

No boot argument is needed.

- Context: 2026-12-28; BlueBubbles Server 1.9.12 on macOS 27.3.1
- Evidence: with library validation off, `0x2` alone ended in `Library Validation failed`, `0x4` alone in `Launch Constraint Violation`, and with `0x6` the helpers for Messages and for FaceTime both connected; on raiden-ei with `0x6` the helper connected to BlueBubbles, and the Apple Account stayed registered for iMessage; `amfid` checks for `0x4` before it reads the preference; <https://docs.bluebubbles.app/private-api/installation> on turning off all of SIP
- Probe: BlueBubbles shows under "Private API Status" whether the helper is connected

## ambrosia-sip-flags

Ambrosia, the firmware of an arm64 macOS guest, starts only the installed macOS and not its Recovery, the only place where `csrutil` can change SIP. Instead it hands the kernel the SIP flags in `CsrActiveConfig` of its own configuration at every start, and changes nothing on the disk. `csrutil status` goes by the disk and still says `enabled`, which also misleads programs that ask it, such as BlueBubbles.

- Context: 2026-12-28; Ambrosia 0.1.5, macOS 27.3.1
- Evidence: Ambrosia's README and `docs/configuration.md`; with `CsrActiveConfig` set to 2, 4 and 6 the kernel reported just these flags, with 2 also after macOS had restarted itself, while `csrutil status` always said `enabled`
- Probe: `/usr/bin/perl -e '$b = "\0" x 4; syscall(483, 1, $b, 4); printf "%#x\n", unpack("L", $b)'` in the guest prints the flags that the kernel has

## rtx-4090d-no-fp4

The RTX 4090 D (Ada, compute capability 8.9) has no native FP4 tensor cores. Inference engines such as vLLM and SGLang unpack NVFP4 weights to FP16 on it, so NVFP4 saves memory and bandwidth rather than compute, whereas FP8 and INT8 have hardware support.

- Context: 2026-12-27; RTX 4090 D 48 GB on paimon, SGLang and vLLM
- Evidence: SGLang's native FP4 path fails with `Invalid backend: 89` unless Marlin unpack is used; vLLM selects `MarlinNvFp4LinearKernel` for all 52 text layers
- Probe: `nvidia-smi --query-gpu=name,compute_cap --format=csv`

## nixos-upgrade-boot-skips-activation

`nixos-rebuild boot` installs the boot loader without running activation scripts. With `allowReboot = true`, NixOS auto-upgrade runs `nixos-rebuild boot` first and reboots directly whenever the kernel, initrd or kernel modules changed, so anything maintained by an activation script (such as copying files to a secondary ESP) is missing on that reboot.

- Context: 2026-12-27; nixpkgs 26.11 `nixos/modules/tasks/auto-upgrade.nix`
- Evidence: `auto-upgrade.nix` runs `nixos-rebuild boot` followed by `shutdown -r +1` when booted and built kernels/initrds differ; on 2026-12-20 paimon booted generation 2066 from `/boot-1` after `nixos-rebuild boot` installed 2067 only to `/boot-0`

## nixos-initrd-secrets-not-kept

`boot.initrd.secrets` stores only a string path, not a Nix store GC root, and the boot loader re-copies that path for every retained generation on each rebuild. Once garbage collection removes the flake source tree it came from, every later rebuild fails. Non-secret files such as TPM2-sealed credentials must be shipped through `boot.initrd.systemd.contents`.

- Context: 2026-12-27; nixpkgs 26.11 `nixos/modules/system/boot/stage-1.nix`, lanzaboote
- Evidence: `stage-1.nix:87` converts the source with `toString source`; paimon rebuilds failed three times in September 2026 with `cp: cannot stat '/nix/store/...-source/hosts/nixos/paimon/zroot.cred'`

## nvidia-exporter-wakes-gpu

On paimon's modified RTX 4090 D 48 GB, querying all ~190 fields with `nvidia-smi` wakes the idle GPU from P8 (~20 W) into P0 (~47 W), and it does not return on its own. Querying only the 13 selected fields leaves it in P8.

- Context: 2026-12-27; RTX 4090 D 48 GB on paimon, `prometheus-nvidia-gpu-exporter`
- Evidence: measured on 2026-10-04: 64 scrapes of the 13-field query kept P8, while the first full-field query moved the card to P0
- Probe: `nvidia-smi --query-gpu=pstate --format=csv`

## nixpkgs-kernel-no-mlx5-tc-offload

nixpkgs kernels leave `NET_TC_SKB_EXT` unset, which silently compiles `MLX5_CLS_ACT` (TC flower hardware offload) out of the inbox `mlx5` driver. SR-IOV and switchdev still work, so Open vSwitch falls back to software forwarding without an error.

- Context: 2026-12-27; nixpkgs 26.11 `pkgs/os-specific/linux/kernel/common-config.nix`, ConnectX-6 Dx on paimon
- Evidence: stock `mlx5_core.ko` lacks `mlx5e_configure_flower`; `common-config.nix` sets `MLX5_CORE_EN` without `NET_TC_SKB_EXT` or `MLX5_CLS_ACT`; paimon's overridden kernel has both `y` and offloads 28 `dp:tc` flows
- Probe: `zgrep -E 'NET_TC_SKB_EXT|MLX5_CLS_ACT' /proc/config.gz && sudo ovs-appctl dpctl/dump-flows -m | grep -c dp:tc`

## networkd-online-before-lan-address

On paimon, `systemd-networkd-wait-online` runs with `--any`, so `network-online.target` is reached as soon as the management port comes up, while the LAN VF address (`192.168.0.22`) can arrive more than ten seconds later. Any service binding directly to that IP fails at boot and exhausts its restart limit.

- Context: 2026-12-27; NixOS 26.11 systemd-networkd on paimon
- Evidence: on 2026-10-28 `network-online.target` completed at 04:54:13, NATS failed five binds by 04:54:15, and `192.168.0.22` arrived at 04:54:29
- Probe: `systemctl cat systemd-networkd-wait-online | grep -- --any`

## grafana-rate-interval

Grafana computes `$__rate_interval` from the Prometheus data source's configured `timeInterval`, not from each job's real scrape interval. When a shared data source sets `timeInterval: 2s` for fast inference jobs, panels querying 1-minute jobs (such as nginx) get windows with fewer than two samples and `rate()` silently returns no data unless those panels set their own `interval: "1m"`.

- Context: 2026-12-27; Grafana 13.3.3 and Prometheus on paimon
- Evidence: against `127.0.0.1:9090` over 6 h, `sum(rate(nginxlog_http_response_count_total[W]))` returned 0 points for W = 30s, 32s and 62s, and 721 points for 4m
- Probe: `curl -sG http://127.0.0.1:9090/api/v1/query --data-urlencode 'query=count(rate(nginxlog_http_response_count_total[32s]))'`

## modelscope-incomplete-mirror

ModelScope is a separate model hub with its own client and cache, not a full mirror of Hugging Face. Official vendor checkpoints are usually present under the same repository name, while community derivatives (such as refusal-removed weights and direction files) often return 404.

- Context: 2026-12-27; ModelScope API queried from paimon
- Evidence: `meta-models/Muse-Glimmer-1.5-30B-{INT4,NVFP4}` returned HTTP 200 on `modelscope.cn/api/v1/models/`, whereas `satellitedown/Muse-Glimmer-1.5-30B-NVFP4-Abliterated` and `alesha-pro/Muse-Glimmer-1.5-30B-refusal-direction` returned 404 (both 200 on Hugging Face)
- Probe: `curl -s -o /dev/null -w '%{http_code}\n' https://modelscope.cn/api/v1/models/satellitedown/Muse-Glimmer-1.5-30B-NVFP4-Abliterated`

## dsh-launch-token

dsh's web interface always requires its own authentication: each process generates a random launch token and prints a link that sets a 30-day session cookie. Its bundled token plugin has no option for a fixed token.

- Context: 2026-12-27; dsh 0.3.0-rc.5 from `llm-agents`
- Evidence: the packaged `dsh-host-authentication-token` README and `docs/config-catalog.md` expose only cookie lifetime and logout settings

## acme-reissue-and-limits

NixOS hashes lego flags, key type, server and account into each certificate's state directory. Changing any of those in `modules/nixos/acme` triggers immediate reissuance of every certificate on every host, sharing Let's Encrypt's weekly duplicate-certificate rate limit of five across hosts that serve the same domain.

- Context: 2026-12-27; nixpkgs 26.11 `nixos/modules/security/acme/default.nix`, lego 5
- Evidence: `hashData` in `acme/default.nix:238`; commit `586c89a7` triggered fleet-wide reissuance on 2026-12-20 and `miliastra` hit the Let's Encrypt limit on lumine

## lego-killed-leaves-challenge

When lego is killed mid-challenge during a DNS-01 renewal, its `_acme-challenge` TXT records stay in Cloudflare. Retries can fail with duplicate-record errors (`81058`), and accumulated records eventually hit Cloudflare's per-name limit (`83011`) or cause Let's Encrypt to pause issuance for the domain until manually unpaused.

- Context: 2026-12-20; lego with Cloudflare DNS-01 on nahida and paimon
- Evidence: error `81058` on 2026-10-01 after a killed unit; error `83011` on 2026-12-20 with 416 leftover `_acme-challenge` TXT records deleted across affected domains

## sops-nix-restart-starts-unit

Under sops-nix's default activation-script mode (`useSystemdActivation = false`), `restartUnits` writes to `/run/nixos/activation-restart-list`, which `switch-to-configuration` starts even if the unit was previously inactive. Services with `autoStart = false` (such as sing-box on odette) must pass an empty `restartUnits` list so a secret update does not start them.

- Context: 2026-12-27; pinned sops-nix `031cadb3` and nixpkgs 26.11 `switch-to-configuration-ng`
- Evidence: `sops-install-secrets/main.go` writes `/run/nixos/activation-restart-list` (using `try-restart` only under systemd activation), and `switch-to-configuration-ng/src/main.rs:2284` starts inactive units from that list
- Probe: `nix eval .#nixosConfigurations.odette.config.sops.useSystemdActivation`

## connectx6-health-error-at-boot

On paimon, the ConnectX-6 Dx logs `firmware internal error` during switchdev setup seconds after boot, before any virtual function exists, and `devlink health` stays in `state error` until the next boot. Hardware offload and SR-IOV guests continue working normally, so that health state alone does not diagnose a network outage.

- Context: 2026-12-27; ConnectX-6 Dx firmware 22.51.2014 on Linux 7.3.10 (also seen on 22.49.1014)
- Evidence: logged on 2026-12-24 05:07:04 during switchdev init; since then zhongli and guoba passed over 40 million packets and OVS offloads 28 `dp:tc` flows
- Probe: `sudo devlink health show pci/0000:c1:00.0 reporter fw`

## home-manager-conflict-stops-activation

Home Manager checks every target file before linking any. A single existing unmanaged file aborts the entire user activation, leaving unrelated files (such as `.zshrc`) missing or stale.

- Context: 2026-12-27; pinned Home Manager on nahida (persistent `/home`, impermanent root)
- Evidence: `modules/files/check-link-targets.sh` collects every clobber error before linking and skips paths with `force = true`; hit twice on nahida (`.config/gh/config.yml` in August 2026 and `.copilot/settings.json` in September 2026), both surfacing as a missing zsh config
- Probe: `journalctl -b -u home-manager-codgi.service`

## gns3-console-ws-unauthenticated

GNS3 Server 2.2 exempts device console WebSocket routes (`/console/ws` and `/console/auto_start_console`) from HTTP Basic Auth even when `auth.enable = true` is configured, leaving guest consoles open to anyone who can reach the HTTP port directly.

- Context: 2026-08-29; GNS3 Server 2.2.x in nixpkgs
- Evidence: observed in `gns3-server` WebSocket route decorators during `01a0f56b`, where `allow_unauthenticated` bypasses Basic Auth on console endpoints

## authelia-mds3-blocks-startup

In Authelia 4.39, enabling WebAuthn FIDO metadata (`metadata.enabled = true`) fetches and validates the FIDO Alliance MDS3 blob during `StartupCheck()`. Even with `cache_policy: relaxed`, a missing, expired, or invalidly signed blob causes Authelia to abort startup rather than degrading gracefully, taking down SSO for the entire fleet.

- Context: 2026-12-27; Authelia 4.39.28 `internal/webauthn/metadata.go`
- Evidence: upstream `StartupCheck()` returns fatal error on cache miss, `p.update.Before(now)` expiry, or certificate validation failure (hit on 2026-08-27 when FIDO Alliance MDS3 served a revoked certificate chain, breaking Authelia startup on paimon)

## sandrone-lacks-ras-reporting

sandrone (Radxa Orion O6, CIX CP8180 / Sky1) has non-ECC LPDDR5 memory with no EDAC memory controller driver, no ACPI APEI/GHES/HEST/BERT error tables, and no ARMv8.2 RAS CPU feature (`ras` absent from `/proc/cpuinfo`). Only PCIe AER capability bits exist on its Cadence root ports, and error reporting is disabled in `DevCtl`.

- Context: 2026-12-27; sandrone on Linux 7.3.11
- Evidence: `/sys/devices/system/edac/mc/` has no `mc*` directories, `/sys/firmware/acpi/tables/` contains no APEI/HEST/BERT/ERST tables, `/proc/cpuinfo` `Features` lacks `ras`, and `dmesg` shows no EDAC/APEI/AER events
- Probe: `ssh sandrone.lan 'ls /sys/devices/system/edac/mc/ /sys/firmware/acpi/tables/ && grep -m1 Features /proc/cpuinfo'`

## systemd-requires-cancels-start

When a unit has `Requires=` and `After=` on another whose first start fails, systemd cancels its start. `Restart=` does not help, because the unit never ran: it stays inactive after the other has recovered, and `systemctl --failed` does not list it. With `Wants=` it starts as soon as the attempt of the other has ended, whatever the result.

- Context: 2026-12-28; systemd 262
- Evidence: on paimon nginx failed at 05:27:24 and ran at 05:27:34, while `prometheus-nginx-exporter`, with `Requires=nginx.service` and `Restart=always`, was still `inactive (dead)` hours later; test units whose dependency failed once behaved the same with `Requires=` and ran with `Wants=`

## nixos-postgresql-target

On NixOS, `postgresql.service` is up before the databases and roles of `ensureDatabases` and `ensureUsers` exist. `postgresql-setup.service` creates them, and `postgresql.target` is reached after it.

- Context: 2026-12-28; nixpkgs 26.11
- Evidence: `nixos/modules/services/databases/postgresql.nix`

## nixpkgs-contracts-draft

Contracts for NixOS modules, in which a consumer states a `request` and reads a `result` from whichever provider fulfils it, are not part of nixpkgs. The RFC is open, its implementation and the contract for backups are drafts, and their field names still differ. The draft for PostgreSQL carries connection details only and does not order services.

- Context: 2026-12-28; RFC 189 and nixpkgs pull requests 506343 and 522054
- Evidence: <https://github.com/NixOS/rfcs/pull/189>, <https://github.com/NixOS/nixpkgs/pull/506343>, <https://github.com/NixOS/nixpkgs/pull/522054>

## nginx-resolves-names-at-start

nginx looks up the host names of its upstreams when it loads its configuration, and does not start if one cannot be resolved. A `server` with `resolve` in an `upstream` that has a `zone` is looked up while nginx runs instead. Until that succeeds the requests that need it fail, those behind `auth_request` with a 500, and nginx keeps trying every few seconds.

- Context: 2026-12-28; nginx 1.31.11
- Evidence: `host not found in upstream "auth.codgician.me"` stopped nginx on paimon on 2026-12-28 and on nahida on 19 days since 2026-11-02; with `resolve`, a test instance started while its resolver was down and asked Authelia within 2 s after the resolver was back
