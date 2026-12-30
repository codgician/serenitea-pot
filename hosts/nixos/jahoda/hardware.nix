{
  config,
  lib,
  pkgs,
  ...
}:
{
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
    };

    kernelModules = [ "kvm-intel" ];
    kernelParams = [
      # Without the IOMMU, a device on a Thunderbolt port can read all memory.
      "iommu.passthrough=0"
      "intel_iommu=on"
    ];

    kernelPackages = pkgs.linuxPackages_7_3;
  };

  # Thunderbolt management daemon
  services.hardware.bolt.enable = true;

  # Stage-2 unlock for code disk using NixOS encrypted device mechanism
  fileSystems."/code".encrypted = {
    enable = true;
    blkDev = "/dev/disk/by-partlabel/disk-code-code";
    label = "crypted-code";
    keyFile = "/sysroot/persist/keys/crypted-code.key";
  };

  hardware.bluetooth.enable = true;

  # Enable OpenGL and VA-API for NVIDIA
  hardware.graphics = {
    enable = true;
    extraPackages = with pkgs; [
      nvidia-vaapi-driver
    ];
  };

  # Global packages
  environment.systemPackages = with pkgs; [
    lm_sensors
    smartmontools
    pciutils
    nvme-cli
    usbutils
    powertop
    nvtopPackages.nvidia
  ];

  # Load nvidia driver for Xorg and Wayland
  services.xserver.videoDrivers = [ "nvidia" ];

  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = true;
    gsp.enable = true;
    nvidiaPersistenced = true;
    open = true;
    nvidiaSettings = true;
    package = config.boot.kernelPackages.nvidiaPackages.production;
  };

  # TPM
  security.tpm2 = {
    enable = true;
    pkcs11.enable = true;
  };

  # Thunderbolt Ethernet - static IP for direct connection
  systemd.network.enable = true;

  # Thunderbolt networking (point-to-point link to odette or a Windows PC)
  systemd.network.networks."10-thunderbolt" = {
    matchConfig.Name = "thunderbolt0";
    address = [ "172.16.0.1/24" ];
    networkConfig.ConfigureWithoutCarrier = true;
    linkConfig.MTUBytes = "62000";
  };

  # Intel CPU microcode
  hardware.cpu.intel.updateMicrocode = lib.mkDefault true;

  hardware.enableRedistributableFirmware = true;

  fileSystems."/persist".neededForBoot = true;
}
