# videobuf2

## videobuf2-compaction-stall

Linux's videobuf2, which makes the buffers of video decoders and encoders, wants them in large pieces and has the kernel move other memory out of the way for each piece. Once files fill the memory as cache, a video session therefore begins late, by seconds in the worst case. macOS in a virtual machine does not wait that long and gives the session up. The pieces only have to be large to keep a list short.

- Context: 2026-12-29; Linux 7.3.11 with the video unit of the CIX P1; the code is the same in mainline of 2026-12-29
- Evidence: on sandrone, with the memory full, the buffers of one 4K decoder took 313 and 370 ms, and 5 and 6 ms when no memory was moved for them. With several sessions of a macOS guest at once, a decoder waited 1.7 to 8.8 seconds
- Probe: `git log -S'__GFP_NOWARN | gfp_flags, order' -- drivers/media/common/videobuf2/videobuf2-dma-sg.c` in a Linux tree shows whether upstream still does it
