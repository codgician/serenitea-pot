{ config, lib, ... }:
let
  cfg = config.codgician.system.auto-upgrade;
in
{
  options.codgician.system.auto-upgrade = {
    enable = lib.mkEnableOption "System auto upgrading.";
  };

  config = lib.mkIf cfg.enable {
    # Auto upgrade
    system.autoUpgrade = {
      enable = true;
      dates = "04:30";
      operation = "switch";
      randomizedDelaySec = "30min";
      allowReboot = true;
      rebootWindow = {
        lower = "04:30";
        upper = "06:30";
      };
    };
  };
}
