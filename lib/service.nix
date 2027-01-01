{ lib, ... }:
{
  # Make user and group on Linux for service
  mkServiceUserGroupLinux =
    name:
    {
      uid ? null,
      gid ? null,
    }:
    {
      users.users.${name} = {
        uid = lib.mkIf (uid != null) uid;
        group = name;
        isSystemUser = true;
      };
      users.groups.${name} = {
        gid = lib.mkIf (gid != null) gid;
      };
    };

  # `systemd.services` of the units that connect to the unit `dep`. They do not require it, because
  # one failed first start of `dep` would then cancel theirs for good.
  # @compass dependencies-retry-at-runtime
  mkUnitDependency =
    dep: units:
    lib.genAttrs units (_: {
      wants = [ dep ];
      after = [ dep ];
      serviceConfig.Restart = lib.mkDefault "on-failure";
    });

  # A misspelled unit would otherwise become an empty service of that name.
  mkUnitAssertions =
    config: option: units:
    map (unit: {
      assertion = config.systemd.services.${unit}.serviceConfig ? ExecStart;
      message = "${option}: there is no service \"${unit}\".";
    }) units;
}
