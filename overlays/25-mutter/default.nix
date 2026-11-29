{ lib, ... }:

# Offer exact fractional scales up to denominator 5 (e.g. 160% on 2256x1504).
# Upstream MR: https://gitlab.gnome.org/GNOME/mutter/-/merge_requests/5244

_: prev:
lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {
  mutter = prev.mutter.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [ ./denominator-5.patch ];
  });
}
