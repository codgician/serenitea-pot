{ lib, ... }:

# Ghostty for GPUs below OpenGL 4.3, e.g. Parallels guests, where virgl stops at 4.0.
# Upstream discussion: https://github.com/ghostty-org/ghostty/discussions/15408
# A separate name because every Linux host installs `ghostty.terminfo`.

_: prev:
lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {
  ghostty-gl33 = prev.ghostty.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./opengl-3.3.patch ];
  });
}
