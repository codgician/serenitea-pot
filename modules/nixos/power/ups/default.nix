{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.codgician.power.ups;
  types = lib.types;
  skuNames = lib.codgician.getNixFileNamesWithoutExt ./skus;
in
{
  options.codgician.power.ups = {
    devices = lib.mkOption {
      type =
        with types;
        attrsOf (submodule {
          options = {
            sku = lib.mkOption {
              type = types.enum skuNames;
              example = builtins.head skuNames;
              description = "SKU of the UPS device.";
            };

            description = lib.mkOption {
              type = with types; nullOr str;
              default = null;
              description = "Description of the UPS.";
            };

            product = lib.mkOption {
              type = with types; nullOr str;
              default = null;
              description = "Product name of the UPS (optional, used for matching device).";
            };

            serial = lib.mkOption {
              type = with types; nullOr str;
              default = null;
              description = "Serial of the UPS (optional, used for matching device).";
            };

            port = lib.mkOption {
              type = with types; nullOr str;
              default = null;
              example = "/dev/ttyS0";
              description = "Port to which the UPS is connected.";
            };

            onDelay = lib.mkOption {
              type = types.int;
              default = 90;
              description = "Time to wait before switching on the UPS (seconds).";
            };

            offDelay = lib.mkOption {
              type = types.int;
              default = 60;
              description = "Time to wait before switching off the UPS (seconds).";
            };

            batteryLow = lib.mkOption {
              type = types.int;
              default = 10;
              description = ''
                Battery charge percentage at which the UPS will shut down.
                Note not all model support this configuration.
              '';
            };
          };
        });
      default = { };
      example = {
        br1500g = {
          sku = "br1500g";
          batteryLow = 20;
        };
      };
      description = "List of UPS device models that are connected.";
    };

    minSupplies = lib.mkOption {
      type = types.int;
      default = 1;
      description = ''
        Minimum number of power supplies that must be online for the UPS to
        consider the system to be powered.
      '';
    };

    sched = {
      shutdownTimer = lib.mkOption {
        type = types.int;
        default = 0;
        description = ''
          Time to wait before shutting down the system (seconds),
          regardless of UPS battery level. Set to 0 to disable.
        '';
      };
    };
  };

  config = lib.mkIf (cfg.devices != { }) {
    sops.secrets = {
      nut-password = { };
      upsmon-password = { };
    };

    power.ups = {
      enable = true;
      mode = "standalone";
      openFirewall = true;
      users = {
        "admin" = {
          actions = [ "SET" ];
          instcmds = [ "ALL" ];
          upsmon = "primary";
          passwordFile = config.sops.secrets.nut-password.path;
        };
        "upsmon".passwordFile = config.sops.secrets.upsmon-password.path;
      };

      # Devices
      ups = builtins.mapAttrs (
        name: value: import (./skus + "/${value.sku}.nix") (value // { inherit lib; })
      ) cfg.devices;

      # Monitor
      upsmon = {
        monitor = builtins.mapAttrs (name: value: {
          user = "admin";
          powerValue = 1;
          type = "master";
          passwordFile = config.sops.secrets.nut-password.path;
          system = name;
        }) cfg.devices;

        settings = {
          MINSUPPLIES = cfg.minSupplies;
          NOTIFYFLAG = [
            [
              "ONLINE"
              "SYSLOG+WALL+EXEC"
            ]
            [
              "ONBATT"
              "SYSLOG+WALL+EXEC"
            ]
            [
              "LOWBATT"
              "SYSLOG+WALL+EXEC"
            ]
            [
              "FSD"
              "SYSLOG+WALL+EXEC"
            ]
            [
              "COMMBAD"
              "SYSLOG+EXEC"
            ]
            [
              "COMMOK"
              "SYSLOG+EXEC"
            ]
            [
              "REPLBATT"
              "SYSLOG+EXEC"
            ]
            [
              "NOCOMM"
              "SYSLOG+EXEC"
            ]
            [
              "SHUTDOWN"
              "SYSLOG+EXEC"
            ]
            [
              "NOPARENT"
              "SYSLOG+EXEC"
            ]
          ];
        };
      };

      upsd = {
        enable = true;
        listen = [
          {
            address = "0.0.0.0";
            port = 3493;
          }
          {
            address = "::";
            port = 3493;
          }
        ];
      };

      schedulerRules = (import ./sched.nix { inherit config pkgs lib; }).outPath;
    };

    # Grafana decides about the alerts. @compass alerts-from-grafana
    services.prometheus.exporters.nut = lib.mkIf config.codgician.services.prometheus.enable {
      enable = true;
      listenAddress = "127.0.0.1";
    };

    codgician.services.prometheus.scrapeConfigs.extraConfigs = lib.mapAttrsToList (name: _: {
      job_name = "ups-${name}";
      metrics_path = "/ups_metrics";
      params.ups = [ name ];
      static_configs = [
        {
          targets = [ "127.0.0.1:${toString config.services.prometheus.exporters.nut.port}" ];
          labels.instance = config.networking.hostName;
        }
      ];
    }) cfg.devices;
  };
}
