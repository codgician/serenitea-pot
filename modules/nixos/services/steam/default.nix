{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.codgician.services.steam;
in
{
  options.codgician.services.steam = {
    enable = lib.mkEnableOption "Steam";
    package = lib.mkPackageOption pkgs "steam" { };
  };

  config = lib.mkIf cfg.enable {
    programs.steam = {
      enable = true;
      inherit (cfg) package;
    };
  };
}
