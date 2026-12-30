# Dash to Dock

## dash-to-dock-pressure-barrier

With `require-pressure-to-show`, Dash to Dock puts a pointer barrier along the dock's edge of every monitor whose dock is hidden, also where that edge borders another monitor, and has no option to leave such an edge out. The barrier stops the pointer only on its way out of the monitor. Once pushed hard enough it stays until the dock has slid in and another 100 ms have passed. `show-delay` is also the time over which pushes add up, so at 0 only a single movement beyond `pressure-threshold` gets through. Without `require-pressure-to-show` there is no barrier, and the dock opens when the pointer rests on the last row of pixels for `show-delay`.

- Context: 2026-12-30; Dash to Dock 110, GNOME Shell 51.1 on Wayland
- Evidence: `_updateBarrier`, `_animateIn` and `_checkDockDwellNow` in the extension's `docking.js`; `PressureBarrier` in GNOME Shell's `layout.js`; https://github.com/micheleg/dash-to-dock/issues/1983
