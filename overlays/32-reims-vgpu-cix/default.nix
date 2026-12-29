{ lib, ... }:

# What runs macOS guests, from nur-packages, for sandrone: its CIX P1 and libvirt.
# @compass hardware-patches-in-overlays

final: prev:
let
  inherit (prev.nur.repos.codgician)
    ambrosia
    qemu-reims-vgpu
    reims-ctl
    reims-vgpu
    ;

  addPatches =
    package: patches:
    package.overrideAttrs (old: {
      patches = (old.patches or [ ]) ++ patches;
    });
in
lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {
  # Its timer does not run at the rate that macOS expects. @compass macos-timer-in-kvm
  ambrosia-cix = addPatches ambrosia [ ./ambrosia-timer-rate.patch ];
  qemu-reims-vgpu-cix = addPatches (qemu-reims-vgpu.override { reims-vgpu = final.reims-vgpu-cix; }) [
    # Only libvirt needs these two. @compass macos-on-libvirt
    ./qemu-virtio-serial.patch
    ./qemu-bdif-drives.patch
    ./qemu-timer-rate.patch
  ];

  # Its GPU's driver, PanVK, lacks two features that metal2vulkan requires.
  reims-vgpu-cix = reims-vgpu.overrideAttrs (old: {
    metal2vulkan = final.applyPatches {
      src = old.metal2vulkan;
      patches = [ ./metal2vulkan-optional-features.patch ];
    };
  });

  reims-ctl-cix = reims-ctl.override {
    ambrosia = final.ambrosia-cix;
    qemu-reims-vgpu = final.qemu-reims-vgpu-cix;
  };
}
