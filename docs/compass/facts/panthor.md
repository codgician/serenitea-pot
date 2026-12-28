# Panthor

## panthor-reclaim-stall

When memory is short, Linux's panthor driver can stop the work of every program on the GPU for minutes. A program that allocates GPU memory then waits for the GPU jobs of other programs, while the driver's scheduler, which those jobs need, waits for a lock that the program holds. It happens only with swap on, because the driver reclaims no GPU memory without it.

- Context: 2026-12-28; Linux 7.3.11 on a Mali-G720; the code came with Linux 7.2 and is the same in mainline of 2026-12-27
- Evidence: seen on sandrone on 2026-12-26, 2026-12-27 and 2026-12-28, for 208 seconds the second time and ten minutes the third; the header of `panthor-reclaim-stall.patch` has the lock order and the kernel's report
- Probe: `git log -S'dma_resv_wait_timeout' -- drivers/gpu/drm/panthor/panthor_gem.c` in a Linux tree shows whether upstream still waits there
