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

## glimmer-engine-speed

On the same card with the same prompts, engines for Muse Glimmer 1.5 30B differ several times in speed. With 1, 4 and 8 streams of short coding prompts, Seppia with the NVFP4 weights writes about 200, 280 and 320 tokens per second, vLLM with the same weights 200, 690 and 1,010, NInfer with INT4 210, 640 and 1,060, and QEngine with INT4 355, 990 and 1,460. When four or eight agents take turns on histories of 20,000 to 90,000 tokens, Seppia finishes 19 to 25 turns per minute, vLLM 58 and 73, NInfer 60 to 77, and QEngine 125 to 150. Larger prompt chunks (`--itl-target-ms 300`) together with 16 restore points (`--checkpoint-slots 16`) raise Seppia from 25 turns to between 32 and 37 with four agents and halve its slowest first tokens. With eight agents they bring no speed and double the slowest first tokens to 24 to 30 seconds. Neither setting helps on its own. A power limit of 425 W instead of 350 W changes QEngine's speed by at most 3 %.

- Context: 2026-12-28; RTX 4090 D 48 GB at 350 W; Seppia 0.8.5, vLLM nightly 20a55dfe, NInfer image of 2026-12-21, QEngine 2.7.0; speculative decoding on in each, refusals removed in each
- Evidence: a benchmark on paimon with fixed histories; two runs with and without the tuning of Seppia, which differed by up to a quarter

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
