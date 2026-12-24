{
  config,
  lib,
  ...
}:
let
  cfg = config.codgician.codgi.ghostty;
in
{
  config = lib.mkIf cfg.enable {
    programs.ghostty.settings = {
      font-size = 11;
      gtk-titlebar-style = "tabs";
      gtk-wide-tabs = false;
    };

    xdg.configFile."xdg-terminals.list".text = "com.mitchellh.ghostty.desktop\n";
    dconf.settings."com/github/stunkymonkey/nautilus-open-any-terminal".terminal = "ghostty";
  };
}
