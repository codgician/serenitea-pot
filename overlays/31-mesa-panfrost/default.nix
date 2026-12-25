{ lib, ... }:

# All of Mesa, with Panfrost able to export GL textures as DMABUFs. Without it Ghostty
# copies every frame through the CPU. Drop it once Mesa implements panfrost_flush_resource().
# A separate name because only hosts with a Mali GPU need it.

_: prev:
lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {
  mesa-panfrost = prev.mesa.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./mesa-panfrost-export.patch ];
  });
}
