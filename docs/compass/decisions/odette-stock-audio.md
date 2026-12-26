---
date: 2026-12-26
principles: [upstream-first]
facts: [rtkit-realtime-limit, redrix-amplifier-safe-gain]
specs: [odette-audio-processed-only, odette-audio-no-echo-cancellation]
---

# odette-stock-audio

**Choice.** odette uses Nixpkgs' stock SOF firmware and unpatched PipeWire and WirePlumber. ChromeOS's speaker tuning and our microphone processing run in standard filter-chain nodes created by WirePlumber. We do not want to maintain local patches long term, and this works well in practice.

**Cost & rejected.** An earlier version ran the same processing inside PipeWire and needed four local patches. The ChromeOS community firmware lost its audio profile when WirePlumber restarted after suspend. The filters now live in the WirePlumber process, so a filter that runs too long takes all sound down with it.

**Reopen if.** WirePlumber crashes turn out to come from these filters and cannot be fixed without a patch, the stock firmware also loses sound after suspend, or the sound is clearly worse than on ChromeOS.

**Unverified.** The comparison with a ChromeOS machine used the earlier firmware and patches; the current setup was only judged by ear.
