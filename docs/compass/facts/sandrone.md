# sandrone

## sandrone-lacks-ras-reporting

sandrone (Radxa Orion O6, CIX CP8180 / Sky1) has non-ECC LPDDR5 memory with no EDAC memory controller driver, no ACPI APEI/GHES/HEST/BERT error tables, and no ARMv8.2 RAS CPU feature (`ras` absent from `/proc/cpuinfo`). Only PCIe AER capability bits exist on its Cadence root ports, and error reporting is disabled in `DevCtl`.

- Context: 2026-12-27; sandrone on Linux 7.3.11
- Evidence: `/sys/devices/system/edac/mc/` has no `mc*` directories, `/sys/firmware/acpi/tables/` contains no APEI/HEST/BERT/ERST tables, `/proc/cpuinfo` `Features` lacks `ras`, and `dmesg` shows no EDAC/APEI/AER events
- Probe: `ssh sandrone.lan 'ls /sys/devices/system/edac/mc/ /sys/firmware/acpi/tables/ && grep -m1 Features /proc/cpuinfo'`
