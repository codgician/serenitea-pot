{
  config,
  lib,
  pkgs,
  ...
}:
let
  chromeosUcm = pkgs.redrix.chromeos-ucm;
  pipewireWithChromeosUcm = pkgs.pipewire.override {
    alsa-lib = pkgs.alsa-lib.override { alsa-ucm-conf = chromeosUcm; };
  };
in

{
  # HP Elite Dragonfly Chromebook with an Alder Lake-U i7-1265U.
  boot = {
    initrd = {
      availableKernelModules = [
        "xhci_pci"
        "nvme"
        "thunderbolt"
        "usb_storage"
        "usbhid"
        "sd_mod"
      ];
      kernelModules = [
        "intel_lpss_pci"
        "tpm_tis_i2c_cr50"
      ];
    };

    kernelModules = [ "kvm-intel" ];
    # cros_peripheral_charger (cros-ec-pchg) exposes the pen garage charger as
    # a 0% "Battery" power supply; UPower/Solid then treat it as a second
    # primary battery and Plasma averages it with BAT0. The EC charges the pen
    # without it.
    blacklistedKernelModules = [ "cros_peripheral_charger" ];
    kernelParams = [
      "iommu.passthrough=0"
      "intel_iommu=on"
      "i915.enable_guc=3" # @compass odette-i915
      # Chromebook DMI selects community firmware; pin only the paired topology.
      "snd_sof.tplg_filename=sof-adl-max98390-rt5682.tplg"
      # Charge DMA-BUF heap buffers to the allocating cgroup, so Android's count
      # against its memory limits.
      "dma_heap.mem_accounting=1"
    ];
    kernelPackages = pkgs.linuxPackages_latest;
    kernelPatches = [
      # The cros-ec-typec patches: @compass odette-usb-c-mode-in-kernel
      # Upstream v3: https://lore.kernel.org/all/20261028090932.27053-1-akuchynski@chromium.org/
      {
        name = "cros-ec-typec-priority-mode-selection";
        patch = pkgs.fetchpatch {
          url = "https://lore-kernel.gnuweeb.org/chrome-platform/20261028090932.27053-2-akuchynski@chromium.org/raw";
          hash = "sha256-Cpj6JMNXCYAWQyWVBpLVkOd2KKwQSf8VYsiLUfRdmh8=";
        };
      }
      {
        name = "cros-ec-typec-altmode-priority";
        patch = pkgs.fetchpatch {
          url = "https://lore-kernel.gnuweeb.org/chrome-platform/20261028090932.27053-3-akuchynski@chromium.org/raw";
          hash = "sha256-CnsizMGXmT6xAziWbA+tOY7bxsz/3hx2pqQLVEFjckI=";
        };
      }
      {
        name = "cros-ec-typec-stop-altmode-work";
        patch = pkgs.fetchpatch {
          url = "https://lore-kernel.gnuweeb.org/chrome-platform/20261018023438.3902617-1-mhun512@gmail.com/raw";
          hash = "sha256-MK1OiHww1L8xbE13FwNbwJi0jVgzifnBtvo1a7vWg68=";
        };
      }
      {
        name = "cros-ec-typec-notifier-first";
        patch = ./kernel/cros-ec-typec-notifier-first.patch;
      }
      {
        name = "cros-ec-typec-usb4-capability";
        patch = ./kernel/cros-ec-typec-usb4-capability.patch;
      }
      {
        name = "cros-ec-typec-usb4-mode-entry";
        patch = ./kernel/cros-ec-typec-usb4-mode-entry.patch;
      }
      # The touchpad misses lid/tablet state; keep its surface off while the
      # panel covers it so its firmware never adapts its baseline to the panel.
      {
        name = "hid-multitouch-redrix-surface";
        patch = ./kernel/hid-multitouch-redrix-surface.patch;
      }
      # Droidloom needs /dev/dma_heap/system to decode audio and video.
      {
        name = "dmabuf-system-heap";
        patch = null;
        structuredExtraConfig = {
          DMABUF_HEAPS = lib.kernel.yes;
          DMABUF_HEAPS_SYSTEM = lib.kernel.yes;
        };
      }
    ];
    zfs.package = pkgs.zfs_unstable;
  };

  services = {
    # Keep the Bluetooth pen independent of keyd's tablet-mode-disabled keyboard.
    udev.extraHwdb = ''
      evdev:input:b0005v18D1p4F80*
       KEYBOARD_KEY_c0190=f14
    '';
    # Reapply power limits when AC state changes (including boot coldplug).

    # Also keep the touchpad's I2C host controller (Alder Lake-P Serial IO
    # I2C Controller #1, the ELAN2703 touchpad's only client) out of
    # runtime suspend. Runtime PM cycling this controller races the
    # i2c-hid transaction and corrupts the touchpad's HID report ("device
    # returned incorrect report" / "incomplete report" in dmesg), which
    # wedges the ELAN2703 until the i2c_hid_acpi driver is unbound and
    # rebound. Pinning the controller active avoids the race entirely.
    udev.extraRules = ''
      SUBSYSTEM=="power_supply", KERNEL=="AC", TAG+="systemd", ENV{SYSTEMD_WANTS}+="rapl-power-limit-select.service"
      SUBSYSTEM=="hidraw", KERNELS=="0018:04F3:323B.*", DRIVERS=="hid-multitouch", TAG+="systemd", ENV{SYSTEMD_WANTS}+="elan-haptune.service"
      SUBSYSTEM=="pci", KERNEL=="0000:00:19.1", ATTR{power/control}="on"
    '';
    fprintd = {
      enable = true;
      # Opt in interactive PAM services explicitly instead of exposing sshd/cups.
      enablePam = false;
      package = pkgs.fprintd-chromium;
    };
    keyd = {
      enable = true;
      keyboards.redrix = {
        ids = [ "0001:0001:a51dd4d3" ];
        settings.main = {
          "leftalt+leftmeta" = "capslock";
        };
        settings.meta = {
          back = "f1";
          backspace = "delete";
          refresh = "f2";
          zoom = "f3";
          scale = "f4";
          sysrq = "f5";
          brightnessdown = "f6";
          brightnessup = "f7";
          kbdillumtoggle = "f8";
          playpause = "f9";
          micmute = "f10";
          mute = "f11";
          volumedown = "f12";
          volumeup = "f13";
        };
      };
    };
    hardware.bolt.enable = true;
    pipewire = {
      package = pipewireWithChromeosUcm;

      # Electron/Chromium clients (Cider, Edge, Teams) ask for ~10 ms buffers,
      # which drags the whole graph down to a 480/512
      # sample quantum. On the powersave governor that is where the xruns show
      # up; keep the graph at the 1024-sample (21 ms) default instead.
      extraConfig.pipewire."92-min-quantum"."context.properties"."default.clock.min-quantum" = 1024;

      wireplumber = {
        package = pkgs.unstable.wireplumber.override {
          pipewire = pipewireWithChromeosUcm;
        };

        extraConfig."51-increase-headroom" = {
          "monitor.alsa.rules" = [
            {
              matches = [ { "node.name" = "~alsa_output.*"; } ];
              actions.update-props."api.alsa.headroom" = 2048;
            }
          ];
        };

        # WirePlumber closes an idle PCM after 5 s; the SOF DSP then hits PCI
        # runtime suspend 2 s later and every new stream pays a firmware
        # resume, which is the source of the gaps/pops at playback start on
        # this card. Keep the built-in outputs open instead.
        extraConfig."51-sof-no-suspend" = {
          "monitor.alsa.rules" = [
            {
              matches = [ { "node.name" = "~alsa_output.pci-0000_00_1f.3.*"; } ];
              actions.update-props."session.suspend-timeout-seconds" = 0;
            }
          ];
        };

        # The generated Pro Audio profile probes every SOF PCM, including the
        # ChromeOS-only Bluetooth offload and 16 kHz DMIC endpoints. Use the UCM
        # HiFi profile exclusively and avoid repeated -EINVAL kernel messages.
        extraConfig."51-disable-pro-audio" = {
          "monitor.alsa.rules" = [
            {
              matches = [ { "device.name" = "~alsa_card.*"; } ];
              actions.update-props."api.acp.disable-pro-audio" = true;
            }
          ];
        };

        # Publish the libcamera camera on demand and hide the 32 raw IPU6 capture
        # nodes from applications.
        extraConfig."camera" = {
          "wireplumber.profiles".main = {
            "monitor.v4l2" = "disabled";
            "monitor.libcamera" = "optional";
          };
        };
      };
    };
  };

  environment.systemPackages = with pkgs; [
    lm_sensors
    smartmontools
    pciutils
    nvme-cli
    usbutils
    powertop
    nvtopPackages.intel
    fw-ectool
  ];

  security = {
    pam.services = {
      # gdm.nix hardcodes pkgs.fprintd instead of config.services.fprintd.package.
      gdm-fingerprint.rules.auth.fprintd.modulePath =
        lib.mkForce "${config.services.fprintd.package}/lib/security/pam_fprintd.so";
      polkit-1.fprintAuth = true;
      sudo.fprintAuth = true;
      sudo-i.fprintAuth = true;
    };

    tpm2 = {
      enable = true;
      pkcs11.enable = true;
    };
  };

  hardware = {
    # Keep the board's amp parameters and use Nixpkgs' paired IPC3 firmware/topology.
    firmware = lib.mkBefore [
      pkgs.redrix.max98390-firmware
      pkgs.sof-firmware # @compass odette-stock-audio
    ];
    bluetooth.enable = true;
    enableRedistributableFirmware = true;
    cpu.intel.updateMicrocode = true;
    sensor.iio.enable = true;
    graphics = {
      enable = true;
      extraPackages = with pkgs; [ intel-media-driver ];
    };
  };

  # keyd remaps only the built-in keyboard here. Preserve its internal status
  # so libinput suppresses the remapped keys in tablet mode as well.
  environment.etc."libinput/local-overrides.quirks".text = ''
    [Odette keyd internal keyboard]
    MatchUdevType=keyboard
    MatchName=keyd virtual keyboard
    MatchVendor=0x0FAC
    MatchProduct=0x0ADE
    AttrKeyboardIntegration=internal
  '';

  powerManagement.cpuFreqGovernor = "powersave";

  codgician.system.impermanence.extraItems = [
    {
      path = "/var/lib/fprint";
      type = "directory";
      user = "root";
      group = "root";
      mode = "0700";
    }
  ];

  # Touchpad thresholds live in volatile firmware state that i2c-hid resets on
  # every suspend/hibernate without re-enumerating the device. udev applies
  # them whenever the driver binds (boot, rebind); sleep targets cover resume.
  systemd.services.elan-haptune =
    let
      sleepTargets = [
        "suspend.target"
        "hibernate.target"
        "hybrid-sleep.target"
        "suspend-then-hibernate.target"
      ];
    in
    {
      description = "Set Odette touchpad click thresholds";
      wantedBy = sleepTargets;
      after = sleepTargets;
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${lib.getExe pkgs.nur.repos.codgician.elan-haptune} set --press-threshold 115 --release-threshold 90 --drag-release-threshold 20";
      };
    };

  # Set PL1/PL2 from the current AC state; Redrix advertises a 35 W PL2.
  # Leave PL4 unchanged; clear any lingering intel_pstate cap.
  # @compass odette-battery-power-loss
  systemd.services.rapl-power-limit-select = {
    description = "Set the RAPL power limit and turbo ceiling for the current AC/battery state";
    wantedBy = [ "multi-user.target" ];
    serviceConfig.Type = "oneshot";
    script = ''
      echo 100 > /sys/devices/system/cpu/intel_pstate/max_perf_pct

      if [ "$(cat /sys/class/power_supply/AC/online 2>/dev/null)" = "1" ]; then
        pl1=20
        pl2=55
      else
        pl1=15
        pl2=35
      fi
      echo $(( pl1 * 1000000 )) > /sys/class/powercap/intel-rapl:0/constraint_0_power_limit_uw
      echo $(( pl2 * 1000000 )) > /sys/class/powercap/intel-rapl:0/constraint_1_power_limit_uw
    '';
  };

  # The Redrix EC otherwise aborts S0ix entry after its firmware timeout.
  systemd.services.cros-ec-timeout = {
    description = "Disable ChromeOS EC suspend timeout";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-modules-load.service" ];
    requires = [ "systemd-modules-load.service" ];
    unitConfig.ConditionPathExists = "/sys/kernel/debug/cros_ec/suspend_timeout_ms";
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      echo 65535 > /sys/kernel/debug/cros_ec/suspend_timeout_ms
    '';
  };

  fileSystems."/persist".neededForBoot = true;
}
