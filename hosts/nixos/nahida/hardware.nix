{ pkgs, lib, ... }:
{
  boot.isContainer = true;

  networking = {
    interfaces.enp193s0f0v1.useDHCP = true;

    # Use systemd-resolved inside the container, which otherwise copies the host's resolv.conf:
    # https://github.com/NixOS/nixpkgs/issues/162686
    useHostResolvConf = lib.mkForce false;
  };

  # The store belongs to paimon, which collects its garbage
  nix.gc.automatic = lib.mkForce false;

  # Keep this selection in sync with Paimon's hardware.nvidia.package.
  environment.systemPackages = [
    pkgs.linuxPackages_7_3.nvidiaPackages.new_feature.bin
  ];
}
