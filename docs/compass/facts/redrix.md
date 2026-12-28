# Redrix

## redrix-studio-style-mic

ChromeOS cancels noise on this laptop only while **Studio-style mic** is turned on in the call panel. The library `nc-ap-dlc` then processes the first microphone channel on the CPU, after WebRTC's echo cancellation. Without it CRAS logs `effect: NoEffects`, and such a recording says nothing about ChromeOS's noise cancellation. The noise reduction in the audio DSP is gone from this laptop.

- Context: 2026-12-28; HP Elite Dragonfly Chromebook (Redrix), ChromeOS 16905.24.0; CRAS source of release R154
- Evidence: a ChromeOS machine of the same model answered `IsStyleTransferSupported` with true and had `nc-ap-dlc` installed, and had logged `effect: NoEffects` while recording on 2026-09-11; `cras/server/processor/src/lib.rs` in chromiumos/third_party/adhd; https://chromium-review.googlesource.com/c/chromiumos/overlays/board-overlays/+/8228128
- Probe: `dbus-send --system --print-reply --dest=org.chromium.cras /org/chromium/cras org.chromium.cras.Control.IsStyleTransferSupported` on ChromeOS

## redrix-amplifier-safe-gain

When the firmware holds no factory calibration for the MAX98390 speaker amplifiers, ChromeOS runs them in safe mode: all four `Digital Volume` controls at 138 (-11 dB) instead of 153 and 155. odette has no such calibration.

- Context: 2026-09-11; HP Elite Dragonfly Chromebook (Redrix), ChromeOS 16805.10.0
- Evidence: a ChromeOS machine of the same model logged `boot_time_calibration failed` and `set_safe_mode: true` with all four controls at 138; odette logged `failed to find key in VPD: dsm_calib_r0_0` on 2026-09-08
