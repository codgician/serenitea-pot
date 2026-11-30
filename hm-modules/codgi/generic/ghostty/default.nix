{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.codgician.codgi.ghostty;
  inherit (pkgs.stdenvNoCC.hostPlatform) isDarwin;
in
{
  options.codgician.codgi.ghostty = {
    enable = lib.mkEnableOption "Ghostty terminal emulator";
    package = lib.mkPackageOption pkgs (if isDarwin then "ghostty-bin" else "ghostty") { };
  };

  config = lib.mkIf cfg.enable {
    programs.ghostty = {
      enable = true;
      inherit (cfg) package;
      enableZshIntegration = true;
      settings = {
        font-family = "Cascadia Mono PL";
        font-size = 11;
        background-opacity = 0.85;
        background-blur = true;
        window-decoration = "auto";
        window-padding-x = 10;
        window-padding-y = 8;
        confirm-close-surface = false;
      };
    };

    home.sessionVariables.TERMINAL = "ghostty";
  };
}
