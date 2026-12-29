{
  config,
  lib,
  ...
}:
let
  cfg = config.codgician.system.common;
in
{
  config = lib.mkIf cfg.enable {
    # Enable OpenSSH
    services.openssh.enable = true;

    # PAM configuration
    security.pam.services.sudo_local = {
      enable = true;
      reattach = true;
      touchIdAuth = true;
      watchIdAuth = true;
    };

    environment = {
      # Disable ssh password authentication
      etc."ssh/sshd_config.d/110-no-password-authentication.conf".text = ''
        PasswordAuthentication no
        KbdInteractiveAuthentication no
      '';

      # Workaround lack of dbus
      variables."GSETTINGS_BACKEND" = "keyfile";
    };

    # zsh
    programs.zsh = {
      enable = true;
      promptInit = "";
    };

    system.defaults = {
      # Unlock country-specific restrictions
      CustomSystemPreferences."/Library/Preferences/.GlobalPreferences.plist".Country = "US";

      # Liquid Glass slider: 0 is clear, 1 is fully tinted
      CustomUserPreferences.NSGlobalDomain.NSGlassTintAmount = 0.5;
    };
  };
}
