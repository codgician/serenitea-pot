{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.codgician.secrets;
  inherit (pkgs.stdenvNoCC.hostPlatform) isDarwin;

  filesDir = lib.codgician.secretsDir + "/files";
  filesPrefix = toString filesDir + "/";
  pubkeys = import (lib.codgician.secretsDir + "/pubkeys.nix");

  # Declared SOPS files living under secrets/files/, keyed by relative filename.
  managedFiles = builtins.listToAttrs (
    map (file: lib.nameValuePair (lib.removePrefix filesPrefix (toString file)) file) (
      lib.unique (
        builtins.filter (file: lib.hasPrefix filesPrefix (toString file)) (
          map (secret: secret.sopsFile) (builtins.attrValues config.sops.secrets)
        )
      )
    )
  );

  missingRecipients = lib.filterAttrs (_: missing: missing != [ ]) (
    lib.mapAttrs (
      _: file:
      let
        data = builtins.fromJSON (builtins.readFile file);
        recipients = map (entry: entry.recipient) (data.sops.age or [ ]);
      in
      builtins.filter (host: !(builtins.elem (pubkeys.hostAge.${host} or null) recipients)) cfg.hosts
    ) (lib.filterAttrs (_: builtins.pathExists) managedFiles)
  );

  disallowedFiles = lib.optionals (cfg.allowedSecrets != null) (
    builtins.filter (name: !(builtins.elem name cfg.allowedSecrets)) (builtins.attrNames managedFiles)
  );
in
{
  options.codgician.secrets = {
    enable = lib.mkEnableOption "codgician sops-nix secrets" // {
      default = true;
    };
    hosts = lib.mkOption {
      type = lib.types.nonEmptyListOf lib.types.str;
      default = [ config.networking.hostName ];
      defaultText = lib.literalExpression "[ config.networking.hostName ]";
      description = ''
        Host identities whose SSH host key may decrypt secrets on this system.
        Every SOPS file declared on this system must be encrypted to all of
        them, so activation succeeds with whichever of those keys is present.
      '';
    };
    allowedSecrets = lib.mkOption {
      type = with lib.types; nullOr (listOf str);
      default = null;
      description = ''
        Optional allowlist of relative filenames under `secrets/files/` that may
        be declared on this system, for multi-identity systems like the
        installer ISO. `null` allows every file.
      '';
    };
  };

  # Every secret defaults to `secrets/files/<name>.sops`.
  options.sops.secrets = lib.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule (
        { name, ... }:
        {
          config.sopsFile = lib.mkDefault (filesDir + "/${name}.sops");
        }
      )
    );
  };

  config = lib.mkMerge [
    { sops.defaultSopsFormat = "binary"; }

    (lib.mkIf cfg.enable {
      assertions =
        lib.mapAttrsToList (name: secret: {
          assertion =
            !secret.neededForUsers
            || (
              (secret.owner == null || secret.owner == "root") && (secret.group == null || secret.group == "root")
            );
          message = "sops.secrets.${name}: neededForUsers requires root:root ownership.";
        }) config.sops.secrets
        ++ lib.mapAttrsToList (file: missing: {
          assertion = false;
          message = ''
            secrets/files/${file} is not encrypted to host(s): ${lib.concatStringsSep ", " missing}.
            Run `nix run .#secrets -- rekey`.
          '';
        }) missingRecipients
        ++ [
          {
            assertion = disallowedFiles == [ ];
            message = "Secrets not in codgician.secrets.allowedSecrets: ${lib.concatStringsSep ", " disallowedFiles}.";
          }
        ];

      sops = {
        age.sshKeyPaths = lib.mkIf isDarwin [ "/etc/ssh/ssh_host_ed25519_key" ];
        # Every recipient is age; importing the RSA host key as a GPG key only
        # adds a missing-key error wherever that key is not in place yet.
        gnupg.sshKeyPaths = [ ];
      };
    })
  ];
}
