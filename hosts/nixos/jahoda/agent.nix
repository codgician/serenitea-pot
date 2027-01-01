# What the work agent needs on this machine.
{
  config,
  lib,
  pkgs,
  ...
}:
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

  # A desktop on no monitor, which the owner joins over RDP. The rule of GDM that allows it goes by
  # the name of this unit. GDM's own unit of that name never starts on NixOS, because it requires
  # gdm.service, which NixOS masks. While he has another desktop, the unit waits for its end.
  # @compass jahoda-desktop-at-boot
  systemd.services."gnome-headless-session@codgi" = {
    description = "Desktop of codgi without a monitor";
    wantedBy = [ "graphical.target" ];
    wants = [ "display-manager.service" ];
    after = [ "display-manager.service" ];
    restartIfChanged = false;
    serviceConfig = {
      DynamicUser = true;
      Group = "gdm";
      Restart = "always";
      RestartSec = "10s";
      RestartSteps = 5;
      RestartMaxDelaySec = "5min";
    };
    script = ''
      while desktop=$(loginctl show-user codgi -P Display)
        [[ -n $desktop && $(loginctl show-session "$desktop" -P Type) != tty &&
          $(loginctl show-session "$desktop" -P State) != closing ]]
      do sleep 5; done
      exec ${pkgs.gdm}/libexec/gdm-new-session codgi --headless
    '';
  };

  # When a desktop ends, GNOME would restart the bus of the user. That disconnects the keyring and
  # the agents, and it kills a login that takes the place of the desktop above.
  systemd.user.services.gnome-session-restart-dbus.enable = false;

  # Programs that wait for the broker see its name on the bus as soon as it can run.
  # @compass identity-broker-needs-display
  systemd.user.services.identity-broker = {
    description = "Microsoft identity broker, started with the desktop";
    wantedBy = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    unitConfig.ConditionUser = "codgi";
    serviceConfig = {
      Type = "oneshot";
      ExecStart = "${lib.getExe' config.systemd.package "busctl"} --user call org.freedesktop.DBus /org/freedesktop/DBus org.freedesktop.DBus StartServiceByName su com.microsoft.identity.broker1 0";
      Restart = "on-failure";
    };
  };

  # No time lies between these two, so the upgrade itself never restarts the machine: with a new
  # kernel, initrd or modules it only installs the system for the next start, and the service below
  # does the rest.
  # @compass jahoda-restarts-when-idle
  system.autoUpgrade.rebootWindow = lib.mkForce {
    lower = "00:00";
    upper = "00:01";
  };
  systemd.services.nixos-upgrade.unitConfig.OnSuccess = [ "restart-when-idle.service" ];
  systemd.services.restart-when-idle = {
    description = "Restart into an upgraded kernel, initrd or modules once no agent is working";
    restartIfChanged = false;
    serviceConfig.Type = "oneshot";
    path = [
      config.home-manager.users.codgi.codgician.codgi.herdr.package
      config.systemd.package
      pkgs.jq
      pkgs.util-linux
    ];
    script = ''
      booted=$(readlink /run/booted-system/{initrd,kernel,kernel-modules})
      built=$(readlink /nix/var/nix/profiles/system/{initrd,kernel,kernel-modules})
      [[ $booted != "$built" ]] || exit 0

      # Three looks in a row, because an agent is idle for a moment between two steps.
      idle=0
      while now=$(date +%H:%M); [[ ! $now < 04:30 && $now < 06:30 ]]; do
        agents=$(runuser -u codgi -- env HOME=${config.users.users.codgi.home} timeout 30 herdr agent list)
        working=$(jq '[.result.agents[] | select(.agent_status == "working")] | length' <<< "$agents")
        if (( working > 0 )); then
          idle=0
        elif (( ++idle == 3 )); then
          systemctl reboot
          exit 0
        fi
        sleep 60
      done
      echo "An upgrade waits for a restart: agents were working, or it is not between 04:30 and 06:30." >&2
      exit 1
    '';
  };
}
