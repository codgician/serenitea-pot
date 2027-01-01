{ lib, pkgs, ... }:
{
  # TPM2-based ZFS root unlock
  # Generate credential: nix run .#mkzfscreds -- zroot > zroot.cred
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
        "vfio"
        "vfio_pci"
        "vfio_iommu_type1"
      ];
    };

    kernelModules = [ "kvm-intel" ];
    kernelPackages = pkgs.linuxPackages_7_3;
    zfs.package = pkgs.zfs_2_4;
    kernelParams = [
      "iommu.passthrough=0"
      "intel_iommu=on"
      "hugepagesz=1G"
      "default_hugepagesz=1G"
      "hugepages=6"
      "pcie_aspm=off"
      "pcie_port_pm=off"
    ];
  };

  # Connected to UPS
  codgician.power.ups.devices.br1500g.sku = "br1500g";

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

  # Enable graphics
  hardware.graphics.enable = true;

  # Global packages
  environment.systemPackages = with pkgs; [
    lm_sensors
    smartmontools
    pciutils
    nvme-cli
    usbutils
    powertop
    nvtopPackages.intel
  ];

  hardware = {
    enableRedistributableFirmware = true;
    cpu.intel.updateMicrocode = true;
  };

  services.thermald.enable = true;

  powerManagement.cpuFreqGovernor = "powersave";
}
