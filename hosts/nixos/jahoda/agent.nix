# What the work agent needs on this machine.
{ config, pkgs, ... }:
{
  # Unlocks the login keyring at boot. Nobody is logged in by that: the login screen still asks for
  # the password.
  # @compass jahoda-keyring-at-boot
  systemd.user.services.login-keyring = {
    description = "Login keyring, unlocked without a login";
    wantedBy = [ "default.target" ];
    unitConfig.ConditionUser = "codgi";
    serviceConfig = {
      Type = "dbus";
      BusName = "org.freedesktop.secrets";
      # Replaces the locked daemon that D-Bus may have started before.
      ExecStart = pkgs.writeShellScript "login-keyring" ''
        exec ${config.security.wrapperDir}/gnome-keyring-daemon \
          --replace --foreground --unlock --components=secrets \
          < <(printf %s "$(< ${config.sops.secrets.codgi-password.path})")
      '';
      Restart = "always"; # Logging out can stop it without a failure.
    };
  };
}
