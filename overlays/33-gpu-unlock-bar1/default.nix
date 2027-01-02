{ lib, inputs, ... }:

# 64 GiB BAR1 capability payload (upstream 84634E1A607A/gpu-unlock-4090-48g-64g-bar1)
# plus a generic root-port BAR1 layout module for NVIDIA GPUs behind their own root port.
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

  bar1-layout-rootport =
    {
      lib,
      stdenv,
      kernel,
      kernelModuleMakeFlags,
    }:
    stdenv.mkDerivation {
      pname = "bar1-layout-rootport";
      version = "unstable-2026-12-22";
      src = lib.fileset.toSource {
        root = ./.;
        fileset = lib.fileset.unions [
          ./Makefile
          ./bar1_layout_rootport.c
        ];
      };
      nativeBuildInputs = kernel.moduleBuildDependencies;

      buildPhase = ''
        runHook preBuild
        make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build \
          M=$PWD modules ${lib.escapeShellArgs kernelModuleMakeFlags}
        runHook postBuild
      '';

      # Install via modules_install so Kbuild generates the .ko.cer files
      # NixOS module aggregation expects when signing is enabled.
      installPhase = ''
        runHook preInstall
        make -C ${kernel.dev}/lib/modules/${kernel.modDirVersion}/build \
          M=$PWD modules_install ${lib.escapeShellArgs kernelModuleMakeFlags} \
          INSTALL_MOD_PATH=$out INSTALL_MOD_DIR=extra DEPMOD=true
        runHook postInstall
      '';

      meta = {
        description = "Generic 64 GiB BAR1 resource layout for root-port NVIDIA GPUs";
        license = lib.licenses.gpl2Only;
        platforms = [ "x86_64-linux" ];
      };
    };
}
