{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.codgician.virtualization.droidloom;

  # Setup copies `share_user_folders = true` from its recipe into this file and
  # keeps whatever value it finds there afterwards.
  unshareUserFolders = pkgs.writeShellScript "droidloom-unshare-user-folders" ''
    set -eu
    spec=/etc/droidloom/cell.json
    [ -e "$spec" ] || exit 0
    json="$(${lib.getExe pkgs.jq} '.share_user_folders = false' "$spec")"
    new="$(${lib.getExe' pkgs.coreutils "mktemp"} "$spec.XXXXXX")"
    printf '%s\n' "$json" > "$new"
    ${lib.getExe' pkgs.coreutils "chmod"} 0644 "$new"
    ${lib.getExe' pkgs.coreutils "mv"} "$new" "$spec"
  '';
in
{
  options.codgician.virtualization.droidloom = {
    enable = lib.mkEnableOption "Droidloom";
    gapps.enable = lib.mkEnableOption "Google apps in Droidloom. Android does not start if this is turned off after its first start";
  };

  config = lib.mkIf cfg.enable {
    programs.droidloom = {
      enable = true;
      gapps = cfg.gapps.enable;
    };

    # Runs after the packaged ExecStartPre, which may rewrite the file.
    systemd.services.droidloomd.serviceConfig.ExecStartPre = [ "${unshareUserFolders}" ];

    # Setup refuses directories writable by others and reads /etc/droidloom as
    # the desktop user.
    codgician.system.impermanence.extraItems =
      map
        (path: {
          type = "directory";
          inherit path;
          mode = "0755";
        })
        [
          "/etc/droidloom"
          "/var/lib/droidloom"
        ];
  };
}
