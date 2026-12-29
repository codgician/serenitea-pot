# udmabuf

## udmabuf-list-limit

Linux's udmabuf joins at most 1,024 separate pieces of memory into one buffer, unless its `list_limit` is raised. macOS spreads a surface over pages of 16 KiB that lie apart, so a surface of more than 16 MiB does not fit into one buffer. A 4K screen in 4:4:4, which High Performance screen sharing sends, is such a surface. The GPU library for macOS guests then cannot draw into the surface itself and has to copy every picture.

- Context: 2026-12-29; Linux 7.3.11, reims-vgpu c65629c1 with our patches, macOS 27.3.1
- Evidence: at 1,024 the library made no image in place over the 3840x2160 surface that the screen is captured to, and named `dma-bufs` as the reason; at 4,096 it made them all. The shared lock screen went from 16 to 20 pictures a second with the higher limit alone
- Probe: start a High Performance session with 4K, then look for `not made in place over its pages (dma-bufs)` in `/var/log/libvirt/qemu/raiden-ei.log`
