# Redrix

## redrix-studio-style-mic

ChromeOS cancels noise on this laptop only while **Studio-style mic** is turned on in the call panel. The library `nc-ap-dlc` then processes the first microphone channel on the CPU, after WebRTC's echo cancellation. Without it CRAS logs `effect: NoEffects`, and such a recording says nothing about ChromeOS's noise cancellation. The noise reduction in the audio DSP is gone from this laptop.

- Context: 2026-12-28; HP Elite Dragonfly Chromebook (Redrix), ChromeOS 16905.24.0; CRAS source of release R154
- Evidence: a ChromeOS machine of the same model answered `IsStyleTransferSupported` with true and had `nc-ap-dlc` installed, and had logged `effect: NoEffects` while recording on 2026-09-11; `cras/server/processor/src/lib.rs` in chromiumos/third_party/adhd; https://chromium-review.googlesource.com/c/chromiumos/overlays/board-overlays/+/8228128
- Probe: `dbus-send --system --print-reply --dest=org.chromium.cras /org/chromium/cras org.chromium.cras.Control.IsStyleTransferSupported` on ChromeOS

## redrix-speaker-close-pop

When Linux closes this laptop's speaker device, the speakers make a faint pop, which can be heard from a normal seat in a quiet room. The driver turns the MAX98390 amplifiers off only after the sound stream has stopped; when they are turned off before, there is no pop. Opening the device makes no sound that a microphone picks up. The beginning of a sound is not lost, even when the sound card was asleep; it only comes about 0.09 s later.

- Context: 2026-12-29; HP Elite Dragonfly Chromebook (Redrix), Linux 7.4.0, stock SOF firmware of nixpkgs 26.11
- Evidence: in a recording with the built-in microphone, each of six closings had a click 10 dB above the noise of the room, and none of six openings did; in a blind test with nothing but silence, the owner heard pops in exactly the two of four segments in which the speakers opened and closed; three beeps were complete in all four runs that woke the sound card; with the four `Spk Switch` controls turned off before each of seven closings, the recording showed no click that stood out from the room's noise; `max98390_dac_event` in `sound/soc/codecs/max98390.c`
- Probe: play a silent file and listen for the pop five seconds after its end

## redrix-amplifier-safe-gain

When the firmware holds no factory calibration for the MAX98390 speaker amplifiers, ChromeOS runs them in safe mode: all four `Digital Volume` controls at 138 (-11 dB) instead of 153 and 155. odette has no such calibration.

- Context: 2026-09-11; HP Elite Dragonfly Chromebook (Redrix), ChromeOS 16805.10.0
- Evidence: a ChromeOS machine of the same model logged `boot_time_calibration failed` and `set_safe_mode: true` with all four controls at 138; odette logged `failed to find key in VPD: dsm_calib_r0_0` on 2026-09-08
