# Panthor

## panthor-reclaim-stall

When memory is short, Linux's panthor driver can stop the work of every program on the GPU for minutes. A program that allocates GPU memory then waits for the GPU jobs of other programs, while the driver's scheduler, which those jobs need, waits for a lock that the program holds. It happens only with swap on, because the driver reclaims no GPU memory without it.

- Context: 2026-12-28; Linux 7.3.11 on a Mali-G720; the code came with Linux 7.2 and is the same in mainline of 2026-12-27
- Evidence: seen on sandrone on 2026-12-26, 2026-12-27 and 2026-12-28, for 208 seconds the second time and ten minutes the third; the header of `panthor-reclaim-stall.patch` has the lock order and the kernel's report
- Probe: `git log -S'dma_resv_wait_timeout' -- drivers/gpu/drm/panthor/panthor_gem.c` in a Linux tree shows whether upstream still waits there

## panthor-timeout-beside-short-programs

When programs that use the GPU start and end in quick succession, a GPU job of another program can hang until the driver gives up on it. The other program's picture then stands still until that program starts again. A running macOS machine is such a program. The cause is not known.

- Context: 2026-12-30; Linux 7.3.11 with sandrone's patches on a Mali-G720; macOS 27.3.1 on reims-vgpu and PanVK, with PanVK's clip distance patch and without
- Evidence: machines for tests lost their picture four times on 2026-12-30, always while small Vulkan programs started one after another beside them: twice on purpose, about four times a second for four minutes, and once after only 14 within ten seconds. The kernel logged `job timeout` for their QEMU each time
- Probe: start a small Vulkan program in a loop beside a macOS machine whose screen moves, and watch `journalctl -kf -g 'job timeout'`
