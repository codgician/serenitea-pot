{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}@args:
let
  inherit (config.codgician) codgi;
  cfg = codgi.antigravity-ide;
  antigravity = import ../antigravity-cli/shared.nix args;

  ideUserDir =
    if pkgs.stdenv.hostPlatform.isDarwin then
      "${config.home.homeDirectory}/Library/Application Support/Antigravity IDE/User"
    else
      "${config.xdg.configHome}/Antigravity IDE/User";

  fontFamily = "'Cascadia Code NF', 'Cascadia Code', monospace";
  ideSettings = {
    "editor.fontFamily" = fontFamily;
    "editor.fontSize" = 14;
    "terminal.integrated.fontFamily" = fontFamily;
    "terminal.integrated.fontSize" = 14;
    "update.mode" = "none";
  };
in
{
  imports = [ ../antigravity-cli ];

  options.codgician.codgi.antigravity-ide = {
    enable = lib.mkEnableOption "Antigravity IDE";
    package = lib.mkPackageOption pkgs [ "unstable" "antigravity-ide" ] { };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      (lib.mkIf (!codgi.antigravity-cli.enable) antigravity.common)
      {
        home.packages = [ cfg.package ];
        home.activation.antigravityIdeSettings = lib.hm.dag.entryAfter [ "linkGeneration" ] (
          antigravity.mergeJson "${ideUserDir}/settings.json" ideSettings
        );
      }
    ]
  );
}
