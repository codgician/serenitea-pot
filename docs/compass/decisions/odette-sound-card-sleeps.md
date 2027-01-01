---
date: 2026-12-29
principles: [upstream-first]
---

# odette-sound-card-sleeps

**Choice.** odette lets its built-in sound card sleep when nothing plays, with WirePlumber's own timeout. That saves battery, and it is what ChromeOS, Windows and other Linux desktops do too.

**Cost & rejected.** The speakers pop faintly a few seconds after a sound ends, and the owner accepts that. The beginning of a sound is not lost, it only comes about 0.09 s later. A rule that kept the outputs open avoided the pop, but the sound card then never slept once a sound had played. A kernel patch that turns the amplifiers off first would probably remove it, but is not worth maintaining. ChromeOS's sound firmware is no way out: when the laptop sleeps while a sound plays, Linux 7.4 still loses track of what it has set up for firmware older than version 2.2.

**Reopen if.** Upstream turns the amplifiers off before the stream stops, the pop turns out to be more annoying than the saved battery is worth, or a measurement on battery shows no noticeable saving.

**Unverified.** The saving was not measured on odette. Similar laptops save between 0.1 and 0.4 W.
