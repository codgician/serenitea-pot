{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.codgician.services.postgresql;
  defaultDataDir = "/var/lib/postgresql";
in
{
  options.codgician.services.postgresql = {
    enable = lib.mkEnableOption "PostgreSQL";
    # null follows system.stateVersion. A new major version starts an empty cluster in its own data
    # directory, so run upgrade-pg-cluster before switching. @compass state-versions-follow-release
    package = lib.mkPackageOption pkgs "postgresql" {
      nullable = true;
      default = null;
      extraDescription = "`null` uses the `system.stateVersion` default of `services.postgresql.package`.";
    };

    enableTCPIP = lib.mkEnableOption "TCP/IP connections";

    port = lib.mkOption {
      type = lib.types.port;
      default = 5432;
      description = "Port for PostgreSQL to listen on.";
    };

    dataDir = lib.mkOption {
      type = lib.types.path;
      default = defaultDataDir;
      description = "The directory where PostgreSQL stores its data.";
    };

    zfsOptimizations = lib.mkEnableOption "Optimization for ZFS.";

    # Access and start order follow from `units`. @compass dependencies-declared-to-provider
    databases = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule (
          { name, ... }:
          {
            options = {
              request.units = lib.mkOption {
                type = lib.types.nonEmptyListOf lib.types.str;
                example = [ "grafana" ];
                description = "Services that connect to the database.";
              };

              result = {
                host = lib.mkOption {
                  type = lib.types.str;
                  default = "/run/postgresql";
                  readOnly = true;
                  description = "Directory of the socket.";
                };
                database = lib.mkOption {
                  type = lib.types.str;
                  default = name;
                  readOnly = true;
                  description = "Name of the database.";
                };
                username = lib.mkOption {
                  type = lib.types.str;
                  default = name;
                  readOnly = true;
                  description = "Role that owns the database, for the system user of the same name.";
                };
              };
            };
          }
        )
      );
      default = { };
      description = "Databases of the services on this host, by name. Declaring one enables PostgreSQL.";
    };
  };

  config = lib.mkMerge [
    { codgician.services.postgresql.enable = lib.mkIf (cfg.databases != { }) true; }

    (lib.mkIf cfg.enable {
      services.postgresql = {
        enable = true;
        package = lib.mkIf (cfg.package != null) cfg.package;
        inherit (cfg) enableTCPIP;
        dataDir = "${cfg.dataDir}/${config.services.postgresql.package.psqlSchema}";
        enableJIT = true;
        settings = {
          inherit (cfg) port;
          full_page_writes = lib.mkIf cfg.zfsOptimizations false; # Not needed for ZFS
        };
        ensureDatabases = lib.attrNames cfg.databases;
        ensureUsers = map (name: {
          inherit name;
          ensureDBOwnership = true;
        }) (lib.attrNames cfg.databases);
      };

      # postgresql.service is up before its databases exist, the target is not.
      systemd.services = lib.mkMerge (
        map (database: lib.codgician.mkUnitDependency "postgresql.target" database.request.units) (
          lib.attrValues cfg.databases
        )
      );

      assertions = lib.concatLists (
        lib.mapAttrsToList (
          name: database:
          lib.codgician.mkUnitAssertions config "codgician.services.postgresql.databases.${name}"
            database.request.units
        ) cfg.databases
      );

      # Ensure data directory exists (for custom paths)
      systemd.tmpfiles.rules = lib.mkIf (cfg.dataDir != defaultDataDir) [
        "d ${cfg.dataDir} 0750 postgres postgres -"
      ];

      # Persist postgresql data directory (only when using default location)
      codgician.system.impermanence.extraItems = lib.mkIf (cfg.dataDir == defaultDataDir) [
        {
          path = cfg.dataDir;
          type = "directory";
          user = "postgres";
          group = "postgres";
          mode = "0750";
        }
      ];

      environment.systemPackages = [ (import ./upgrade-pg-cluster.nix { inherit config lib pkgs; }) ];
    })
  ];
}
