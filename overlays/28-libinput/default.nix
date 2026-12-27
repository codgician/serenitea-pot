{ lib, ... }:

# Release held keys before paired touchpads drop their DWT listeners, so
# disable-while-typing cannot stay stuck after tablet mode.
# Upstream MR: https://gitlab.freedesktop.org/libinput/libinput/-/merge_requests/1519

final: prev:
lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {
  libinput =
    if lib.versionOlder prev.libinput.version "1.33" then
      prev.libinput.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [
          (final.fetchpatch {
            url = "https://gitlab.freedesktop.org/libinput/libinput/-/commit/e51594979c736984373530c5d1478675c6408ce1.patch";
            includes = [ "src/evdev.c" ];
            hash = "sha256-aQF7Fyg5LN0sNcMy04SYmvv6vtKwCHpkZBg3N952UGE=";
          })
        ];
      })
    else
      prev.libinput;
}
