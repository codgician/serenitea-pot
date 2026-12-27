{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.codgician.virtualization.libvirt;
in
{
  options.codgician.virtualization.libvirt = {
    enable = lib.mkEnableOption "the libvirt host: libvirtd with swtpm, and NixVirt for the domains, networks and pools the host declares";

    package = lib.mkPackageOption pkgs "libvirt" { };
  };

  config = lib.mkIf cfg.enable {
    virtualisation.libvirtd = {
      enable = true;
      inherit (cfg) package;
      qemu.swtpm.enable = true;
      onBoot = "start";
      onShutdown = "shutdown";
      startDelay = 3;
    };

    virtualisation.libvirt = {
      enable = true;
      swtpm.enable = true;
    };

    # Updates the definitions before onBoot starts the domains from them.
    systemd.services.nixvirt.before = [ "libvirt-guests.service" ];

    codgician.system.impermanence.extraItems = [
      {
        type = "directory";
        path = "/var/lib/libvirt";
        mode = "0755"; # QEMU may run as a user of its own
      }
      {
        type = "directory";
        path = "/var/lib/swtpm-localca";
      }
    ];
  };
}
