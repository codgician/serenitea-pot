---
date: 2026-12-28
facts: [redrix-studio-style-mic, rtkit-realtime-limit]
specs: [odette-audio-speech-microphone]
depends: [odette-stock-audio, packages-in-nur]
---

# odette-chromeos-noise-model

**Choice.** odette's built-in microphone cancels noise with ChromeOS's own library, `nc-ap-dlc`, which Nix downloads from Google. It is what this laptop runs under ChromeOS, and it removes typing, which WebRTC's noise suppression leaves as loud as before. We leave out style transfer, ChromeOS's second step: it removes no noise and drops everything above 12 kHz. Our 20 dB of sensitivity gain comes after the library, not before it as in ChromeOS: the library works equally well from -67 to +13 dBFS, and ChromeOS's order clips loud speech.

**Cost & rejected.** The library is closed, so we cannot fix it, and a crash in it stops all sound, because it runs inside WirePlumber. While recording it takes about 12% of one efficiency core, five times as much as WebRTC. DeepFilterNet is open source, but it would sound different from ChromeOS. The noise reduction in the audio DSP needs ChromeOS's private firmware, and Google removed it from this laptop.

**Reopen if.** WirePlumber crashes in this library, Google takes the download away, or speech sounds worse than on ChromeOS with Studio-style mic turned on.

**Unverified.** The measurements used recorded speech with synthetic noise, not the laptop's microphone.
