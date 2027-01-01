# macOS

## macos-guest-upgrade

An arm64 macOS guest cannot upgrade its own system. `reims-ctl upgrade` does it from outside while the guest is off: it writes the new macOS around the guest's data. A macOS boots only with patches that were made for it. The upgrade writes new ones to `config.cpio`, beside the disk.

- Context: 2026-12-27; reims-ctl 739e76a3 and 90f89769, libvirt 12.8.0
- Evidence: copies of guests with macOS 15.6.1 and 27.3 started under libvirt with 27.3.1 and all test files after the upgrade; with the patches of 15.6.1 the upgraded one did not start. reims-ctl fbc266bd has no such command yet

## macos-cursor-over-moving-wallpaper

Screen Sharing's High Performance type sends the display as four strips and leaves out a strip that macOS says did not change. While the cursor of the lock screen's password field blinks over a wallpaper that moves, macOS says of each new picture of the wallpaper that only the cursor changed, and says the rest one refresh later. The three strips above the cursor are then left out for seconds at a time and fall behind the lowest. Nothing that the video encoder of the host could say truthfully prevents it, and a Mac's own encoder says no more than ours. With a cursor that does not blink (Accessibility, "Prefer non-blinking cursor"), the lock screen's too, the strips stay together.

- Context: 2027-01-01; macOS 27.3.1 as a guest on reims-vgpu with a local display of 3024x1890, a session in four strips
- Evidence: with a number in each picture of the wallpaper, the strips showed different numbers 66 % of the time, up to 22 pictures apart, and never with the cursor that does not blink; a DTrace of WindowServer showed the late report. Whether a real Mac as the host does the same is not tested
