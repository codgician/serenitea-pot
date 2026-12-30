# Panthor

## panthor-reclaim-stall

When memory is short, Linux's panthor driver can stop the work of every program on the GPU for minutes. A program that allocates GPU memory then waits for the GPU jobs of other programs, while the driver's scheduler, which those jobs need, waits for a lock that the program holds. It happens only with swap on, because the driver reclaims no GPU memory without it.

- Context: 2026-12-28; Linux 7.3.11 on a Mali-G720; the code came with Linux 7.2 and is the same in mainline of 2026-12-27
- Evidence: seen on sandrone on 2026-12-26, 2026-12-27 and 2026-12-28, for 208 seconds the second time and ten minutes the third; the header of `panthor-reclaim-stall.patch` has the lock order and the kernel's report
- Probe: `git log -S'dma_resv_wait_timeout' -- drivers/gpu/drm/panthor/panthor_gem.c` in a Linux tree shows whether upstream still waits there

## panthor-timeout-beside-short-programs

When a program starts or stops using the GPU while others are drawing, the GPU's firmware sometimes gives one of the others the shader cores it has asked for, but does not wake it up. That program then waits forever, and so does everyone who needs those cores, until Linux's panthor driver gives up on its job after five seconds. Its picture then stands still until the program starts again. A running macOS machine is such a program. Suspending the program on the GPU and resuming it frees it; changing its priority does not.

- Context: 2026-12-31; Linux 7.3.11 with sandrone's patches on a Mali-G720, with firmware 3.13.0 and 3.6.0; macOS 27.3.1 on reims-vgpu and PanVK, and native Vulkan programs
- Evidence: machines for tests lost their picture four times on 2026-12-30, and raiden-ei once on 2026-12-31, always while small Vulkan programs started one after another beside them. Native programs lost the GPU the same way, and never while nothing started or stopped. The header of `panthor-forgotten-resource.patch` has the state of the queues
- Probe: with that patch, set `/sys/module/drm/parameters/debug` to 2, start a small Vulkan program in a loop beside three that draw, and watch `journalctl -kf -g 'FW forgot'`; a firmware that logs nothing there in several minutes no longer needs the patch
