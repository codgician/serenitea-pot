{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) types;
  cfg = config.codgician.virtualization.waydroid;
in
{
  options.codgician.virtualization.waydroid = {
    enable = lib.mkEnableOption "waydroid";

    package = lib.mkPackageOption pkgs "waydroid" { } // {
      default = if config.networking.nftables.enable then pkgs.waydroid-nftables else pkgs.waydroid;
      defaultText = lib.literalExpression "if config.networking.nftables.enable then pkgs.waydroid-nftables else pkgs.waydroid";
    };

    autoStart = lib.mkOption {
      type = types.bool;
      default = false;
      description = ''
        Start waydroid-container automatically at boot. When disabled, the
        container service remains available for manual or D-Bus activation.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    virtualisation.waydroid = {
      enable = true;
      inherit (cfg) package;
    };

    systemd.services.waydroid-container.wantedBy = lib.mkIf (!cfg.autoStart) (lib.mkForce [ ]);

    # Waydroid CLI checks waydroid.cfg and rootfs as the calling user, but the
    # container service creates /var/lib/waydroid as 0750 root:root.
    systemd.tmpfiles.rules = [
      "z /var/lib/waydroid 0755 root root -"
    ];

    environment.systemPackages = [
      pkgs.waydroid-helper
      pkgs.nur.repos.codgician.waydroid-script
    ];

    codgician.system.impermanence.extraItems = [
      {
        type = "directory";
        path = "/var/lib/waydroid";
      }
    ];
  };
}
