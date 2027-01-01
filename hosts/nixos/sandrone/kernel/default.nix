{
  inputs,
  lib,
  pkgs,
}:
let
  inherit (lib.kernel) yes;

  # The cix-linux-main repo ships its patches as one-per-file under
  # `patches-7.3/`, refreshed for the current linux-7.3.y. `builtins.attrNames`
  # (used inside `getRegularFileNames`) already returns names alphabetically
  # sorted, which matches upstream's `0001-…`, `0002-…` ordering. Enumerate
  # the original source to avoid import-from-derivation during evaluation.
  patchDir = "${inputs.cix-linux-main}/patches-7.3";

  # Upstream patches whose context no longer matches linux-7.3.y, replaced in
  # place so later patches still apply on top of them. Drop each entry once
  # cix-linux-main rebases it.
  refreshedPatches = {
    # 7.3.10 made the irq callbacks take the irqsave variant of this lock.
    "0017-gpio-add-acpi-support-to-cadence-driver.patch" =
      pkgs.runCommand "0017-gpio-add-acpi-support-to-cadence-driver.patch" { }
        ''
          substitute ${patchDir}/0017-gpio-add-acpi-support-to-cadence-driver.patch $out \
            --replace-fail 'guard(gpio_generic_lock)(' 'guard(gpio_generic_lock_irqsave)('
        '';
  };

  # Makes all GPU memory non-cacheable, which breaks GPU atomics. Mainline's
  # coherent path is right for Sky1 once sky1-gpu-no-slc.patch is applied.
  coherencyRework = "00114-drm-panthor-rework-bus-coherency-to-ACE-Lite-ACE-NON.patch";

  patchNames = builtins.filter (lib.hasSuffix ".patch") (lib.codgician.getRegularFileNames patchDir);

  cixPatches =
    assert lib.assertMsg (builtins.elem coherencyRework patchNames)
      "cix-linux-main no longer ships ${coherencyRework}; recheck sky1-gpu-no-slc.patch";
    map (name: {
      inherit name;
      patch = refreshedPatches.${name} or "${patchDir}/${name}";
    }) (lib.remove coherencyRework patchNames);

  localPatches = [
    # Build fix for a defect in the downstream CIX patchset.
    {
      name = "cix-kernel-fixes";
      patch = ./kernel-fixes.patch;
    }
    # Keeps the power rails that the firmware turned on, such as that of the root SSD.
    {
      name = "cix-acpi-power-state";
      patch = ./acpi-power-state.patch;
    }
    # Keeps EFI runtime calls and optee calls from overlapping, which can leave one waiting forever.
    {
      name = "efi-optee-serialize";
      patch = ./efi-optee-serialize.patch;
    }
    # Arms only deadlines that can still fire. A missed one hangs the machine.
    {
      name = "sky1-gpt-broadcast";
      patch = ./sky1-gpt-broadcast.patch;
    }
    # The display controller cannot read the system cache, so GPU writes must
    # bypass it. Drop once CIX's upstream Sky1 GPU series is in the kernel.
    {
      name = "sky1-gpu-no-slc";
      patch = ./sky1-gpu-no-slc.patch;
    }
    # Reclaims GPU memory without waiting for GPU jobs, which stopped the GPU for minutes.
    {
      name = "panthor-reclaim-stall";
      patch = ./panthor-reclaim-stall.patch;
    }
    # Restarts programs that the GPU's firmware left waiting when another one started or ended.
    {
      name = "panthor-forgotten-resource";
      patch = ./panthor-forgotten-resource.patch;
    }
    # Makes video buffers without moving memory for them, which took seconds once files filled it.
    {
      name = "vb2-dma-sg-stall";
      patch = ./vb2-dma-sg-stall.patch;
    }
  ];

  # Kconfig settings the CIX patches need but which aren't yet picked up
  # automatically by nixpkgs `common-config.nix` for our profile.
  cixExtraConfig = {
    name = "cix-sky1-extra-config";
    patch = null;
    structuredExtraConfig = {
      # One core drives both USBSS and USBSSP. Build it and the Sky1 glue in,
      # so initrd has a USB keyboard; arm64's defconfig makes both modules.
      USB_CDNS_SUPPORT = yes;
      USB_CDNS3 = yes;
      USB_CDNS3_HOST = yes;
      USB_CDNSP_SKY1 = yes;
      # The rear USB-C controllers (\_SB.SUB0/SUB2) are dual-role: their
      # cores set dr_mode "otg", and cdns_core_init_role() then requires
      # both host and device support. Without device support the core fails
      # with -ENXIO, registers no USB role switch, and the rts5453 PD driver
      # defers forever. The USB-A cores are host-only and are unaffected.
      USB_CDNS3_GADGET = yes;
      # The two rear USB3-A controllers share CIXH2034's PHY. Without this
      # provider, the Sky1 wrapper's PHY dependency check defers forever.
      PHY_CIX_USB3 = yes;
      # The Sky1 reset driver is a bool without `default ARCH_CIX`. Sky1 USB
      # requires its reset lines; without the provider, every controller
      # defers probe and initrd has no USB keyboard.
      RESET_SKY1 = yes;
      # A bool without a default since sky1-gpt-broadcast.patch.
      SKY1_GPT_TIMER = yes;
    };
  };
in
cixPatches ++ localPatches ++ [ cixExtraConfig ]
