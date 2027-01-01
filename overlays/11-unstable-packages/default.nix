{ fromUnstable, ... }:

fromUnstable [
  "cider-2"
  "nextcloud-talk-desktop"
  "splayer-next"
  "prl-tools"
  "sing-box"
  "sing-geoip"
  "nexttrace"
  "zfs_unstable"
  "matrix-tuwunel"
  "looking-glass-client"
  # 2.8.5 in nixos-26.11 hangs for good once its UPS drops off USB:
  # https://github.com/networkupstools/nut/issues/3437
  "nut"
]
