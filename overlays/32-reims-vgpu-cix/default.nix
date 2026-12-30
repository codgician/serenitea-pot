{ lib, ... }:

# What runs macOS guests, from nur-packages, for sandrone: its CIX P1 and libvirt.
# @compass hardware-patches-in-overlays

final: prev:
let
  inherit (prev.nur.repos.codgician) qemu-reims-vgpu reims-ctl reims-vgpu;
in
lib.optionalAttrs prev.stdenv.hostPlatform.isLinux {
  qemu-reims-vgpu-cix =
    (qemu-reims-vgpu.override { reims-vgpu = final.reims-vgpu-cix; }).overrideAttrs
      (old: {
        # Only libvirt needs these two. @compass macos-on-libvirt
        patches = (old.patches or [ ]) ++ [
          ./qemu-virtio-serial.patch
          ./qemu-bdif-drives.patch
        ];
      });

  # Its GPU's driver, PanVK, lacks two features that metal2vulkan requires.
  reims-vgpu-cix = reims-vgpu.overrideAttrs (old: {
    metal2vulkan = final.applyPatches {
      src = old.metal2vulkan;
      patches = [ ./metal2vulkan-optional-features.patch ];
    };
  });

  reims-ctl-cix = reims-ctl.override { qemu-reims-vgpu = final.qemu-reims-vgpu-cix; };
}
