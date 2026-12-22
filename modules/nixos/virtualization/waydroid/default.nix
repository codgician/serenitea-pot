{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) types;
  cfg = config.codgician.virtualization.waydroid;

  # Android's shared storage inside a user's Waydroid data (XDG_DATA_HOME/waydroid/data).
  androidStorage = user: "${config.users.users.${user}.home}/.local/share/waydroid/data/media/0";

  mkShareService =
    name: share:
    let
      storage = androidStorage share.user;
      target = "${storage}/${share.target}";
      mountScript = pkgs.writeShellScript "waydroid-share-${name}" ''
        set -eu
        if [ ! -d ${lib.escapeShellArg target} ]; then
          install -d -m 2770 -o "$(stat -c %u ${lib.escapeShellArg storage})" \
            -g "$(stat -c %g ${lib.escapeShellArg storage})" ${lib.escapeShellArg target}
        fi
        # Android sees the folder owned like the one it replaces (MediaProvider uid or media_rw,
        # media_rw group, which gets the host owner's rights); files Android creates land on the
        # host owned by the share's user.
        exec ${lib.getExe' pkgs.bindfs "bindfs"} \
          -u "$(stat -c %u ${lib.escapeShellArg target})" \
          -g "$(stat -c %g ${lib.escapeShellArg target})" \
          -p g=u \
          --create-for-user=${lib.escapeShellArg share.user} \
          --create-for-group=${lib.escapeShellArg config.users.users.${share.user}.group} \
          ${lib.escapeShellArg share.source} ${lib.escapeShellArg target}
      '';
    in
    lib.nameValuePair "waydroid-share-${name}" {
      description = "Waydroid shared folder ${share.source} -> ${share.target}";
      # The container rbinds the user's data when a session starts, so mount before that.
      wantedBy = [ "waydroid-container.service" ];
      before = [ "waydroid-container.service" ];
      partOf = [ "waydroid-container.service" ];
      path = [
        pkgs.coreutils
        pkgs.util-linux
      ];
      # Android storage exists only after the user's first Waydroid session.
      unitConfig = {
        ConditionPathIsDirectory = storage;
        RequiresMountsFor = [
          share.source
          storage
        ];
      };
      serviceConfig = {
        Type = "forking";
        ExecStart = mountScript;
        ExecStop = "${pkgs.util-linux}/bin/umount ${lib.escapeShellArg target}";
      };
    };
in
{
  options.codgician.virtualization.waydroid = {
    enable = lib.mkEnableOption "waydroid";

    package = lib.mkPackageOption pkgs "waydroid" { } // {
      default = if config.networking.nftables.enable then pkgs.waydroid-nftables else pkgs.waydroid;
      defaultText = lib.literalExpression "if config.networking.nftables.enable then pkgs.waydroid-nftables else pkgs.waydroid";
    };

    autoStart = lib.mkOption {
      type = types.bool;
      default = false;
      description = ''
        Start waydroid-container automatically at boot. When disabled, the
        container service remains available for manual or D-Bus activation.
      '';
    };

    sharedFolders = lib.mkOption {
      type = types.attrsOf (
        types.submodule (
          { name, ... }:
          {
            options = {
              user = lib.mkOption {
                type = types.str;
                description = "User whose Waydroid data receives the folder; files Android creates are owned by them.";
              };
              source = lib.mkOption {
                type = types.str;
                description = "Host directory to share.";
              };
              target = lib.mkOption {
                type = types.strMatching "[^/]+";
                default = name;
                description = "Folder in Android's shared storage (/sdcard) that shows the source.";
              };
            };
          }
        )
      );
      default = { };
      example = lib.literalExpression ''
        {
          Download = {
            user = "alice";
            source = "/home/alice/Downloads";
          };
        }
      '';
      description = "Host folders mounted into Android's shared storage of a user's Waydroid.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = lib.mapAttrsToList (name: share: {
      assertion =
        builtins.match "[A-Za-z0-9_.-]+" name != null
        && !builtins.elem share.target [
          "."
          ".."
        ]
        && config.users.users ? ${share.user};
      message = "codgician.virtualization.waydroid.sharedFolders.${name}: name must match [A-Za-z0-9_.-]+, target must not be . or .., and user must be declared.";
    }) cfg.sharedFolders;

    virtualisation.waydroid = {
      enable = true;
      inherit (cfg) package;
    };

    systemd.services = lib.mapAttrs' mkShareService cfg.sharedFolders // {
      waydroid-container.wantedBy = lib.mkIf (!cfg.autoStart) (lib.mkForce [ ]);
    };

    # Waydroid CLI checks waydroid.cfg and rootfs as the calling user, but the
    # container service creates /var/lib/waydroid as 0750 root:root.
    systemd.tmpfiles.rules = [
      "z /var/lib/waydroid 0755 root root -"
    ];

    environment.systemPackages = [
      pkgs.waydroid-helper
      pkgs.nur.repos.codgician.waydroid-script
    ];

    codgician.system.impermanence.extraItems = [
      {
        type = "directory";
        path = "/var/lib/waydroid";
      }
    ];
  };
}
