# PanVK

## panvk-pilot-shaders

PanVK, the Vulkan driver for Mali GPUs, computes for each pixel again what is the same for every pixel of a draw. A draft for upstream does that work once for each draw, in a small shader that runs ahead of it. Our `mali-panvk` package has the draft with corrections of its own. It is off unless `PANVK_DEBUG` names `pilot`.

- Context: 2026-12-29; [Mesa merge request 47362](https://gitlab.freedesktop.org/mesa/mesa/-/merge_requests/47362) at 2a77f6d8, on the Mali-G720 of sandrone
- Evidence: macOS's lock screen with its moving wallpaper, sent at 3840x2160 by High Performance screen sharing, reached 29 pictures a second with it and at most 22 without when the two were compared; eight later sessions with it had 22 to 28
- Probe: compare the pictures a second of the shared lock screen with and without `PANVK_DEBUG=pilot`
