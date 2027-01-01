{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.codgician.services.redis;
  defaultRootDir = "/var/lib";

  # Canonical per-instance directory name, matching the upstream redis module:
  #   "" -> "redis", "foo" -> "redis-foo"
  redisName = name: "redis" + lib.optionalString (name != "") ("-" + name);

  # The path systemd's StateDirectory manages for an instance.
  stateDir = name: "/var/lib/${redisName name}";

  # Source directory under the custom root for an instance.
  rootedDir = name: "${cfg.rootDir}/${redisName name}";

  # All enabled redis server instances.
  enabledServers = lib.filterAttrs (_: srv: srv.enable) config.services.redis.servers;

  usingDefaultRoot = cfg.rootDir == defaultRootDir;
in
{
  options.codgician.services.redis = {
    package = lib.mkPackageOption pkgs "redis" { default = "valkey"; };

    # Access and start order follow from `units`. @compass dependencies-declared-to-provider
    instances = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule (
          { name, ... }:
          {
            options = {
              request = {
                units = lib.mkOption {
                  type = lib.types.nonEmptyListOf lib.types.str;
                  example = [ "open-webui" ];
                  description = "Services that connect to the server. They join its group.";
                };
                user = lib.mkOption {
                  type = lib.types.nullOr lib.types.str;
                  default = null;
                  description = "User the server runs as. Null for one of its own.";
                };
              };

              result.socket = lib.mkOption {
                type = lib.types.str;
                default = config.services.redis.servers.${name}.unixSocket;
                defaultText = lib.literalExpression "config.services.redis.servers.<name>.unixSocket";
                readOnly = true;
                description = "Path of the socket.";
              };
            };
          }
        )
      );
      default = { };
      description = "Servers of the services on this host, by name.";
    };

    rootDir = lib.mkOption {
      type = lib.types.path;
      default = defaultRootDir;
      example = "/xpool/appdata";
      description = ''
        Root directory under which every enabled redis server instance keeps its
        state. Each instance lives at `''${rootDir}/redis-<name>`.

        When left at the default (`${defaultRootDir}`), each instance's state
        directory is registered with impermanence so it survives root wipes.

        When set to a custom location, impermanence registration is skipped (the
        location is assumed to live on persistent storage) and
        `''${rootDir}/redis-<name>` is bind-mounted onto the
        `/var/lib/redis-<name>` path that systemd's StateDirectory manages. This
        relocates both the data and the generated `redis.conf` while leaving the
        upstream redis module untouched.
      '';
    };
  };

  config = lib.mkMerge [
    {
      services.redis = {
        inherit (cfg) package;
        servers = lib.mapAttrs (
          _: instance:
          {
            enable = true;
            unixSocketPerm = 660;
          }
          // lib.optionalAttrs (instance.request.user != null) {
            inherit (instance.request) user;
            inherit (config.users.users.${instance.request.user}) group;
          }
        ) cfg.instances;
      };

      systemd.services = lib.mkMerge (
        lib.concatLists (
          lib.mapAttrsToList (name: instance: [
            (lib.codgician.mkUnitDependency "${redisName name}.service" instance.request.units)
            (lib.genAttrs instance.request.units (_: {
              serviceConfig.SupplementaryGroups = [ config.services.redis.servers.${name}.group ];
            }))
          ]) cfg.instances
        )
      );

      assertions = lib.concatLists (
        lib.mapAttrsToList (
          name: instance:
          lib.codgician.mkUnitAssertions config "codgician.services.redis.instances.${name}"
            instance.request.units
        ) cfg.instances
      );
    }

    # Default root: persist each instance's state directory via impermanence.
    (lib.mkIf usingDefaultRoot {
      codgician.system.impermanence.extraItems = lib.mapAttrsToList (name: srv: {
        type = "directory";
        path = stateDir name;
        inherit (srv) user group;
      }) enabledServers;
    })

    # Custom root: relocate each instance onto ${rootDir} via a bind mount,
    # leaving the upstream module's hardcoded /var/lib/redis-<name> paths intact.
    (lib.mkIf (!usingDefaultRoot && enabledServers != { }) {
      # Create each bind source. tmpfiles runs after local-fs.target (and so
      # after zfs-mount.service, which is Before=local-fs.target), guaranteeing
      # /xpool-style pools are mounted first and the dirs land on persistent
      # storage. This mirrors the other services' custom-path handling.
      systemd.tmpfiles.rules = lib.mapAttrsToList (
        name: srv: "d ${rootedDir name} 0700 ${srv.user} ${srv.group} -"
      ) enabledServers;

      # Each redis-<name>.service pulls and orders after its bind mount.
      systemd.services = lib.mapAttrs' (
        name: _:
        lib.nameValuePair (redisName name) {
          unitConfig.RequiresMountsFor = [ (stateDir name) ];
        }
      ) enabledServers;

      # Bind each source onto the StateDirectory path via a dedicated mount unit.
      # systemd.mounts (not fileSystems) keeps this out of local-fs.target. The
      # source lives on a late-mounted pool, so DefaultDependencies is disabled to
      # avoid an ordering cycle and the shutdown ordering is re-added manually.
      # The mount is fail-closed against ZFS so it never binds a root-fs fallback;
      # redis-<name>.service orders after it via RequiresMountsFor, so its
      # StateDirectory chown/chmod runs against the bind-mounted target.
      systemd.mounts = lib.mapAttrsToList (name: _: {
        description = "Bind ${rootedDir name} to ${stateDir name}";
        what = rootedDir name;
        where = stateDir name;
        type = "none";
        options = "bind";
        requires = lib.optional config.boot.zfs.enabled "zfs-mount.service";
        after = lib.optional config.boot.zfs.enabled "zfs-mount.service";
        unitConfig.DefaultDependencies = false;
        conflicts = [ "umount.target" ];
        before = [ "umount.target" ];
      }) enabledServers;
    })
  ];
}
