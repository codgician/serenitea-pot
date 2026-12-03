{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.codgician.services.samba;
  userCfg = config.codgician.users;
  types = lib.types;
in
{
  options.codgician.services.samba = {
    enable = lib.mkEnableOption "Samba server.";
    package = lib.mkPackageOption pkgs "samba" { default = "sambaFull"; };

    users = lib.mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = ''
        List of users that has access to samba file shares.
      '';
    };

    shares = lib.mkOption {
      type = types.attrsOf (types.attrsOf types.unspecified);
      default = { };
      description = ''
        A set describing shared resources. Passes through to `services.samba.shares`.
        See {command}`man smb.conf` for options.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # Samba configurations
    services.samba = {
      enable = true;
      inherit (cfg) package;
      openFirewall = true;

      nsswins = false;
      smbd.enable = true;
      nmbd.enable = true;
      winbindd.enable = false;

      settings = cfg.shares // {
        global = {
          "server min protocol" = "SMB3";
          "server multi channel support" = "yes";
          "server string" = config.networking.hostName;
          "netbios name" = config.networking.hostName;
          "wins support" = "yes";
          "invalid users" = [ "root" ];
          "security" = "user";

          "workgroup" = "WORKGROUP";
          "local master" = "yes";
          "preferred master" = "yes";
          "dns proxy" = "no";

          "strict sync" = "no";

          "smb2 leases" = "yes";
          "kernel oplocks" = "no";
          "oplock break wait time" = "0";

          "vfs objects" = "catia fruit streams_xattr aio_pthread";
          "aio read size" = "1";
          "aio write size" = "1";

          "fruit:aapl" = "yes";
          "fruit:model" = "MacSamba";
          "fruit:posix_rename" = "yes";
          "fruit:metadata" = "stream";
          "fruit:nfs_aces" = "no";
          "fruit:veto_appledouble" = "no";
          "fruit:delete_empty_adfiles" = "yes";
        };
      };
    };

    # Make shares visible to Windows clients
    services.samba-wsdd = {
      enable = true;
      openFirewall = true;
      hostname = config.networking.hostName;
    };

    # Make sure user passwords are updated
    systemd.services.samba-smbd.serviceConfig.ExecStartPre = lib.getExe (
      pkgs.writeShellApplication {
        name = "samba-password-refresh";
        text =
          let
            samba = config.services.samba.package;
            mkCommand =
              user:
              let
                passwordFile = config.sops.secrets.${userCfg.${user}.passwordSecret}.path;
              in
              ''
                echo "Refreshing samba password for: ${user}"
                (cat ${passwordFile}; cat ${passwordFile};) | ${samba}/bin/smbpasswd -s -a "${user}"
              '';
          in
          ''
            # Ensure samba private directory structure exists
            install -d -m 700 /var/lib/samba/private /var/lib/samba/private/msg.sock

            # Initialize passdb if it doesn't exist
            if [ ! -f /var/lib/samba/private/passdb.tdb ]; then
              echo "Initializing samba passdb..."
              ${samba}/bin/pdbedit -L > /dev/null 2>&1 || true
            fi

            ${lib.pipe cfg.users [
              (builtins.map mkCommand)
              (builtins.concatStringsSep "\n")
            ]}
          '';
      }
    );

    # Plaintext passwords fed to smbpasswd (read as root)
    sops.secrets = lib.listToAttrs (
      map (user: lib.nameValuePair userCfg.${user}.passwordSecret { }) (
        builtins.filter (user: userCfg ? ${user} && userCfg.${user}.passwordSecret != null) cfg.users
      )
    );

    # Persist data
    codgician.system.impermanence.extraItems = [
      {
        type = "directory";
        path = "/var/lib/samba";
      }
    ];

    # Assertions
    assertions =
      let
        mkUserAssertion = user: {
          assertion = userCfg ? ${user} && userCfg.${user}.passwordSecret != null;
          message = ''
            User "${user}" must have plain password file configured when samba is enabled.
          '';
        };
      in
      builtins.map mkUserAssertion cfg.users;
  };
}
