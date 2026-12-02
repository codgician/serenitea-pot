{ lib, ... }:

final: prev:
lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {
  # Set StartupWMClass so GNOME/Wayland docks match the window (wmclass: com.nextcloud.talk).
  # Upstream PR: https://github.com/NixOS/nixpkgs/pull/595969
  nextcloud-talk-desktop = prev.nextcloud-talk-desktop.overrideAttrs (old: {
    desktopItems = map (
      item:
      item.override (prevItem: {
        startupWMClass = "com.nextcloud.talk";
      })
    ) old.desktopItems;
  });
}
