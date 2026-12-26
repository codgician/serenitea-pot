---
date: 2026-12-26
---

# odette-i915

**Choice.** odette uses the i915 graphics driver for now, with its GuC and HuC firmware turned on. We want to move to xe, the newer driver, once it is stable on this machine.

**Cost & rejected.** odette stays on the older driver. xe was tried in September 2026 and dropped because it hung.

**Reopen if.** xe runs on odette without hanging.
