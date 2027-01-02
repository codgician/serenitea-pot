{
  config,
  lib,
  pkgs,
  ...
}:

let
  hostGpuBdf = "0000:81:00.0";
  vfioGpuBdf = "0000:82:00.0";
  vfioGpuPmPaths = [
    "/sys/bus/pci/devices/${vfioGpuBdf}/.."
    "/sys/bus/pci/devices/${vfioGpuBdf}"
    "/sys/bus/pci/devices/0000:82:00.1"
  ];
in
{
  # TPM2-based ZFS root unlock
  # Generate credential: nix run .#mkzfscreds -- zroot > zroot.cred
  # Note: default PCRs include PCR 2 (add-in card option ROMs), so re-run after flashing NIC/GPU firmware.
  codgician.system.zfs-unlock = {
    enable = true;
    devices.zroot.credentialFile = ./zroot.cred;
  };

  boot = {
    initrd = {
      availableKernelModules = [
        "xhci_pci"
        "ahci"
        "nvme"
        "usb_storage"
        "usbhid"
        "sd_mod"
      ];

      kernelModules = [
        "tpm_crb"
        "vfio"
        "vfio_pci"
        "vfio_iommu_type1"
        "ast"
      ];
    };

    kernelModules = [
      "kvm-amd"
    ];
    # For the kernel's own mlx5 driver. NVIDIA's DOCA-OFED broke vDPA and needs patches for each
    # kernel. nixpkgs leaves NET_TC_SKB_EXT unset, and offload is then off without an error.
    # From the host's own package set, never from pkgs.unstable.
    # @compass matching-packages-from-one-set
    kernelPackages = pkgs.linuxPackagesFor (
      pkgs.linux_7_3.override {
        structuredExtraConfig = with lib.kernel; {
          NET_TC_SKB_EXT = yes;
          MLX5_CLS_ACT = yes;
          MLX5_SF = yes;
        };
      }
    );

    kernelParams = [
      "video=VGA-1:1440x900@60"
      "fbcon=map:0"
      # Omit 10de:2783 (4070 SUPER) here so stage 2 gpu-unlock runs before vfio-pci binds it;
      # keep idle D3 off so VFIO idle/VM shutdown does not drop AON unlock state.
      "vfio-pci.ids=10de:22bc,10de:25b8,10de:2291"
      "vfio_pci.disable_idle_d3=1"
      "gpu_unlock.ad104_experimental=1"
      # Resize 4090 D BAR1 to 64 GiB natively after gpu_unlock advertises bit 16.
      "nvidia.NVreg_EnableResizableBar=1"
      "amd_pstate=active"
      "hugepagesz=1G"
      "default_hugepagesz=1G"
      "hugepages=16"
      "kvm_amd.npt=1"
      "kvm_amd.avic=1"
      "kvm_amd.force_avic=1"
      "iommu.passthrough=0"
      "amd_iommu=force_isolation"
      "amd_iommu_intr=vapic"
    ];

    extraModulePackages = with config.boot.kernelPackages; [ mstflint_access ];

    zfs = {
      extraPools = [
        "fpool"
        "opool"
        "xpool"
      ];
      forceImportAll = true;
      # requestEncryptionCredentials handled by zfs-unlock module; other pools by zfs-mount preStart
      package = pkgs.zfs_2_4;
    };
  };

  # ZFS load keys
  systemd.services."zfs-mount".preStart = "${lib.getExe config.boot.zfs.package} load-key -a";

  # Specify boot-0 as the primary ESP partition
  boot.loader.efi.efiSysMountPoint = "/boot-0";
  # Not copied from /boot-0 by an activation script: auto-upgrade runs `nixos-rebuild boot`, which
  # skips those and would leave /boot-1 one generation behind.
  boot.lanzaboote.extraEfiSysMountPoints = [ "/boot-1" ];

  # Mount efi partitions at boot
  fileSystems = {
    "/boot-0".neededForBoot = true;
    "/boot-1".neededForBoot = true;
    "/persist".neededForBoot = true;
  };

  # Hardware-specific global packages
  environment.systemPackages = with pkgs; [
    lm_sensors
    pciutils
    smartmontools
    nvme-cli
    usbutils
    powertop
    nvtopPackages.nvidia
    mstflint
  ];

  # TPM
  security.tpm2 = {
    enable = true;
    abrmd.enable = true;
    pkcs11.enable = true;
  };

  # Enable OpenGL
  hardware.graphics.enable = true;

  # Load nvidia driver for Xorg and Wayland
  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = true;
    gsp.enable = true;
    nvidiaPersistenced = true;
    open = true;
    nvidiaSettings = true;
    # Keep this selection in sync with hosts/nixos/nahida/hardware.nix.
    package = config.boot.kernelPackages.nvidiaPackages.latest;
  };

  # Unlock the host's 48GB RTX 4090 D and guoba's passthrough RTX 4070 SUPER
  # before udev/nvidia bind; leave the A2000 untouched.
  hardware.gpu-unlock = {
    enable = true;
    targets = [
      hostGpuBdf
      vfioGpuBdf
    ];
    rtx4090dExperimental = true;
    # Its firmware adds 70 MB to every initrd, and two kernels then no longer fit the ESPs.
    initrd = false;
    package = config.boot.kernelPackages.callPackage pkgs.gpu-unlock-bar1 { };
    firmwarePackage = pkgs.callPackage pkgs.gpu-unlock-firmware-bar1 {
      gpu-unlock = config.hardware.gpu-unlock.package;
    };
  };

  # Pre-assign vfio-pci to the 4070 SUPER so host nvidia can never grab it even
  # if gpu_unlock fails; bind vfio-pci with D3cold disabled right after unlock.
  systemd.services.gpu-unlock = {
    preStart = ''
      set -eu
      printf 'vfio-pci\n' > "/sys/bus/pci/devices/${vfioGpuBdf}/driver_override"
    '';
    postStart = ''
      set -eu
      for dev in ${lib.escapeShellArgs vfioGpuPmPaths}; do
        printf '0\n' > "$dev/d3cold_allowed"
        printf 'on\n' > "$dev/power/control"
      done
      printf '%s\n' ${lib.escapeShellArg vfioGpuBdf} > /sys/bus/pci/drivers_probe
      test -e "/sys/bus/pci/drivers/vfio-pci/${vfioGpuBdf}"
    '';
  };

  # Restore the 4090 D's missing P5/P3/P2 levels: GSP loads the board's own
  # VBIOS with those level bytes re-enabled, relocated by Vix Editor. NUR
  # supplies the module and the driver patch.
  hardware.nvidia-vbios-override = {
    enable = true;
    images.${hostGpuBdf} = ./vbios.bin;
  };

  # Limit nvidia GPU TDP. 425 W made the card hotter and QEngine at most 3 % faster.
  systemd.services.nvidia-gpu-config = {
    description = "Configure NVIDIA GPU";
    wantedBy = [ "multi-user.target" ];
    path = [ config.hardware.nvidia.package.bin ];
    script = ''
      echo 'Limiting NVIDIA GPU TDP to 350W...'
      nvidia-smi -pl 350
      nvidia-smi -rmc
    '';
    serviceConfig.Type = "oneshot";
  };

  # Enable use of nvidia card in containers
  hardware.nvidia-container-toolkit.enable = true;

  # Connected to UPS
  codgician.power.ups.devices.br1500g = {
    sku = "br1500g";
    batteryLow = 20;
  };

  hardware = {
    enableRedistributableFirmware = true;
    cpu.amd.updateMicrocode = true;
  };

  powerManagement = {
    cpuFreqGovernor = "powersave";
    powertop = {
      enable = true;
      # Keep powertop --auto-tune from re-enabling runtime PM on the unlocked VFIO GPU.
      postStart = ''
        for dev in ${lib.escapeShellArgs vfioGpuPmPaths}; do
          printf 'on\n' > "$dev/power/control"
        done
      '';
    };
  };

  # Configure energy_performance_preference and lower scaling_min_freq floor.
  # The amd-pstate driver defaults scaling_min_freq to lowest_nonlinear_freq (1523 MHz),
  # but for idle power savings we want cores to drop all the way to cpuinfo_min_freq.
  systemd.services."amd-pstate-epp-init" = {
    description = "Configure power policy for AMD P-State EPP";
    wantedBy = [ "multi-user.target" ];
    after = [ "cpufreq.service" ];
    script = ''
      for policy_path in /sys/devices/system/cpu/cpufreq/policy*/; do
        min_freq=$(cat "$policy_path/cpuinfo_min_freq")
        echo "$min_freq" > "$policy_path/scaling_min_freq"
        echo "balance_performance" > "$policy_path/energy_performance_preference"
      done
    '';
    serviceConfig.Type = "oneshot";
  };
}
