{
  config,
  lib,
  pkgs,
  ...
}:
let
  serviceName = "sing-box";
  inherit (lib) types;
  cfg = config.codgician.services.${serviceName};
  user = serviceName;
  group = serviceName;
in
{
  imports =
    builtins.concatMap (lib.codgician.getNixFilePaths) [
      ./clients
      ./servers
    ]
    ++ [ ./tun.nix ];

  options.codgician.services.${serviceName} = {
    enable = lib.mkEnableOption serviceName;
    package = lib.mkPackageOption pkgs "sing-box" { };

    autoStart = lib.mkOption {
      type = types.bool;
      default = true;
      description = ''
        Start sing-box automatically at boot. When disabled, the configured
        service remains available for manual start and stop through systemctl.
        This does not enforce that an already-running service stays stopped.
      '';
    };

    domain = lib.mkOption {
      type = with types; nullOr str;
      default = null;
      description = "Domain for this sing-box server.";
    };

    users = lib.mkOption {
      type = with lib.types; listOf str;
      default = [ ];
      description = ''
        List of user names that can access sing-box server(s).
      '';
    };
  };

  # General settings
  config = lib.mkIf cfg.enable {
    services.sing-box = {
      enable = true;
      inherit (cfg) package;
      settings = {
        log = {
          disabled = false;
          level = "warn";
          timestamp = true;
        };

        dns.servers = [
          {
            type = "local";
            tag = "local";
          }
        ];

        outbounds = [
          {
            tag = "outbound-direct";
            type = "direct";
            domain_resolver.server = "local";
          }
        ];
      };
    };

    systemd.services.sing-box.wantedBy = lib.mkIf (!cfg.autoStart) (lib.mkForce [ ]);

    # Configure user and group for running sing-box
    systemd.services.sing-box.serviceConfig = {
      User = user;
      Group = group;
    };

    users = {
      users.${user} = {
        inherit group;
        isSystemUser = true;
      };
      groups.${group} = { };
    };

    # ACME
    codgician.acme = lib.mkIf (cfg.domain != null) {
      ${cfg.domain}.enable = true;
    };

    # Secrets
    sops.secrets = lib.genAttrs (builtins.map (x: "sing-${x}-password") cfg.users) (name: {
      owner = user;
      inherit group;
      mode = "0600";
      # sops-nix also starts a unit that was not running, so leave out one that does not start by
      # itself.
      restartUnits = lib.optional cfg.autoStart "sing-box.service";
    });
  };
}
