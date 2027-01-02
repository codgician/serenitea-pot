{ lib, inputs, ... }:

# 64 GiB BAR1 capability payload (upstream 84634E1A607A/gpu-unlock-4090-48g-64g-bar1)
# for RTX 4090 / 4090 D; Linux 7.3 + nvidia.NVreg_EnableResizableBar=1 handles the
# PCI resource and root-port bridge window resize natively.
# @compass hardware-patches-in-overlays
_: prev:
let
  nurPkgs = "${inputs.nur-codgician.outPath}/pkgs";
  patchPkg =
    path: patch:
    let
      fn = import path;
    in
    lib.mirrorFunctionArgs fn (
      args:
      (fn args).overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ patch ];
      })
    );
in
lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {
  gpu-unlock-bar1 = patchPkg "${nurPkgs}/gpu-unlock" ./gpu-unlock-bar1.patch;
  gpu-unlock-firmware-bar1 = patchPkg "${nurPkgs}/gpu-unlock-firmware" ./firmware-bar1.patch;
}
