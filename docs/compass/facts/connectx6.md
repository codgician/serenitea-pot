# ConnectX-6

## connectx6-health-error-at-boot

On paimon, the ConnectX-6 Dx logs `firmware internal error` during switchdev setup seconds after boot, before any virtual function exists, and `devlink health` stays in `state error` until the next boot. Hardware offload and SR-IOV guests continue working normally, so that health state alone does not diagnose a network outage.

- Context: 2026-12-27; ConnectX-6 Dx firmware 22.51.2014 on Linux 7.3.10 (also seen on 22.49.1014)
- Evidence: logged on 2026-12-24 05:07:04 during switchdev init; since then zhongli and guoba passed over 40 million packets and OVS offloads 28 `dp:tc` flows
- Probe: `sudo devlink health show pci/0000:c1:00.0 reporter fw`
