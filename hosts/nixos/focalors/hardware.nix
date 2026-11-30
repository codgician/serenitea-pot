{ lib, pkgs, ... }:
{
  boot = {
    initrd = {
      availableKernelModules = [
        "xhci_pci"
        "sr_mod"
      ];
    };

    supportedFilesystems = [
      "vfat"
      "zfs"
    ];
    kernelPackages = pkgs.linuxPackages_6_18;
    zfs.package = pkgs.zfs_2_4;
    kernelParams = [ "video=Virtual-1:3024x1890@120" ];
  };

  fileSystems."/persist".neededForBoot = true;

  hardware.parallels.enable = true;

  # prlcc dynamically loads GTK/GDK to inspect the Wayland screen, but the
  # nixpkgs wrapper does not expose them.
  systemd.user.services.prlcc = {
    environment.LD_LIBRARY_PATH = lib.makeLibraryPath [ pkgs.gtk3 ];
    # prlcp crashes while cleaning up Wayland objects if systemd sends
    # SIGTERM to all prlcc helpers concurrently. Let prlcc exit cleanly,
    # then have systemd kill any remaining helpers without running cleanup.
    serviceConfig.KillMode = "mixed";
  };

  # Disable until Parallels' Linux vTPM passes systemd's TPM2_TestParms AES-128-CFB capability check.
  systemd.tpm2.enable = false;
  security.tpm2 = {
    enable = true;
    pkcs11.enable = true;
  };

  nix.settings = {
    extra-platforms = [ "x86_64-linux" ];
    extra-sandbox-paths = [
      "/run/binfmt"
    ];
  };
}
