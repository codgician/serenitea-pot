---
date: 2026-12-27
facts: [sandrone-lacks-ras-reporting]
---

# rasdaemon-on-bare-metal

**Choice.** `codgician.services.rasdaemon` is enabled on bare-metal hosts whose platform exposes hardware error reporting (EDAC memory controllers, CPU MCE, or ACPI APEI/GHES)—currently the x86 bare-metal fleet (`paimon`, `fischl`, `jahoda`, `odette`, `zibai`). Virtual machines, containers, and ARM boards without EDAC/APEI/ARM RAS reporting (`sandrone`) leave it disabled.

**Cost & rejected.** `sandrone` does not log PCIe AER events via `rasdaemon`, which is acceptable because its Cadence root ports do not even enable AER reporting and it has no ECC memory or CPU RAS reporting. Enabling `rasdaemon` uniformly on every bare-metal host including `sandrone` was rejected because it adds a daemon and SQLite store that collect nothing meaningful there.
