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

  cixPatches = map (name: {
    inherit name;
    patch = refreshedPatches.${name} or "${patchDir}/${name}";
  }) (builtins.filter (lib.hasSuffix ".patch") (lib.codgician.getRegularFileNames patchDir));

  localPatches = [
    # Build fix for a defect in the downstream CIX patchset.
    {
      name = "cix-kernel-fixes";
      patch = ./kernel-fixes.patch;
    }
    # Preserve firmware-owned ACPI GPIO and regulator state. Without this,
    # stage-2 powers off the mounted root NVMe before its command timeout.
    {
      name = "cix-acpi-power-state";
      patch = ./acpi-power-state.patch;
    }
    # EFI variables are StandaloneMM inside OP-TEE, reached by the firmware's
    # runtime MM driver as a second OP-TEE client. Keep it from running while
    # an optee driver call is in flight, or OP-TEE can wake one client's
    # waiter through the other and the fTPM probe hangs forever.
    {
      name = "efi-optee-serialize";
      patch = ./efi-optee-serialize.patch;
    }
    # CIX's GPT driver is the tick-broadcast device for the timer-stopping
    # idle states; arm only deadlines its equality comparator can still hit.
    {
      name = "sky1-gpt-broadcast";
      patch = ./sky1-gpt-broadcast.patch;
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
