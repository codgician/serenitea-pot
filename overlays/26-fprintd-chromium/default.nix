{ lib, ... }:

# Chromium OS EC fingerprint Match-On-Chip driver (crfpmoc).
# Upstream MR: https://gitlab.freedesktop.org/libfprint/libfprint/-/merge_requests/512
# Pinned from base 91012c36900b442ab081c397fe4b6efcf1551dfe to head 56442591a5c302a906289f30988fb50fc3d82ed6.

final: prev:
lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {
  libfprint-chromium = prev.libfprint.overrideAttrs (old: {
    patches = (old.patches or [ ]) ++ [
      ./crfpmoc-mr512.patch
      # Fix MR 512 regressions (56442591/4bc227b1/70a8236c); see patch header.
      ./crfpmoc-fixes.patch
    ];
  });

  fprintd-chromium = prev.fprintd.override {
    libfprint = final.libfprint-chromium;
  };
}
