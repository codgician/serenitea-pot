{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.codgician.codgi.ghostty;
in
{
  config = lib.mkIf cfg.enable {
    codgician.codgi.ghostty.package = lib.mkDefault pkgs.ghostty-bin;
    # Ghostty assumes 72 DPI on macOS and 96 on Linux: 14 here is close to 11 there.
    programs.ghostty.settings.font-size = 14;
  };
}
