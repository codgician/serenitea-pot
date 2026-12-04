# Where declared secrets come from, which ones a set of host identities may
# declare, where a secret needed before users exist lands, and what home
# modules bridge into the system. Decryption itself is sops-nix's.
{ lib, pkgs, ... }:
let
  node = lib.codgician.mkNixosSystem {
    hostName = "secrets";
    inherit (pkgs.stdenv.hostPlatform) system;
    modules = [
      (
        { config, ... }:
        {
          boot.loader.grub.device = "nodev";
          fileSystems."/" = {
            device = "/dev/vda";
            fsType = "ext4";
          };
          system.stateVersion = "26.05";

          # Every declared secret must be encrypted to both.
          codgician.secrets.hosts = [
            "jahoda"
            "lumine"
          ];

          sops.secrets = {
            github-access-token = { };
            # Outside secrets/files/, so exempt from the recipient check.
            test-password = {
              sopsFile = ./fixtures/test-password;
              neededForUsers = true;
            };
          };
          users.users.loginuser = {
            isNormalUser = true;
            hashedPasswordFile = config.sops.secrets.test-password.path;
          };
        }
      )
    ];
  };
  inherit (node) config;
  nodeWith = module: (node.extendModules { modules = [ module ]; }).config;

  # What the secrets module rejects, by the first line of its message.
  rejected =
    module:
    lib.sort lib.lessThan (
      lib.filter
        (
          message:
          lib.any (prefix: lib.hasPrefix prefix message) [
            "sops.secrets."
            "secrets/files/"
            "Secrets not in codgician.secrets.allowedSecrets"
          ]
        )
        (
          map (check: lib.head (lib.splitString "\n" check.message)) (
            lib.filter (check: !check.assertion) (nodeWith module).assertions
          )
        )
    );

  # codgi with a home module that needs a secret file and a template.
  bridged = nodeWith {
    codgician.users.codgi.enable = true;
    home-manager.users.codgi = {
      home.stateVersion = "26.05";
      codgician.codgi.oh-my-pi.enable = true;
    };
  };

  expectations = {
    "a secret's default source" = {
      actual = {
        inherit (config.sops.secrets.github-access-token) sopsFile format;
      };
      expected = {
        sopsFile = lib.codgician.secretsDir + "/files/github-access-token.sops";
        format = "binary";
      };
    };

    "a secret needed before users exist" = {
      actual = {
        inherit (config.sops.secrets.test-password) neededForUsers;
        hashedPasswordFile = config.users.users.loginuser.hashedPasswordFile;
      };
      expected = {
        neededForUsers = true;
        hashedPasswordFile = "/run/secrets-for-users/test-password";
      };
    };

    "what the secrets module accepts" = {
      actual = rejected { };
      expected = [ ];
    };

    "a secret needed before users exist owned by a user" = {
      actual = rejected {
        users.users.testsvc = {
          isSystemUser = true;
          group = "testsvc";
        };
        users.groups.testsvc = { };
        sops.secrets.test-password.owner = "testsvc";
      };
      expected = [ "sops.secrets.test-password: neededForUsers requires root:root ownership." ];
    };

    "a secret not encrypted to every host identity" = {
      actual = rejected { sops.secrets.anubis-ed25519-private-key-hex = { }; };
      expected = [
        "secrets/files/anubis-ed25519-private-key-hex.sops is not encrypted to host(s): jahoda."
      ];
    };

    "a secret outside the allowlist" = {
      actual = rejected {
        codgician.secrets.allowedSecrets = [ "github-access-token.sops" ];
        sops.secrets.exa-api-key = { };
      };
      expected = [ "Secrets not in codgician.secrets.allowedSecrets: exa-api-key.sops." ];
    };

    "secrets a home module asks for" = {
      actual = {
        litellmOwner = bridged.sops.secrets.litellm-user-api-key.owner;
        # Only rendered into the template, as root.
        exaOwnedByRoot = lib.elem bridged.sops.secrets.exa-api-key.owner [
          null
          "root"
        ];
        templateOwner = bridged.sops.templates.omp-env.owner;
        templateRefersExa = lib.hasInfix bridged.sops.placeholder.exa-api-key bridged.sops.templates.omp-env.content;
      };
      expected = {
        litellmOwner = "codgi";
        exaOwnedByRoot = true;
        templateOwner = "codgi";
        templateRefersExa = true;
      };
    };
  };

  failures = lib.filterAttrs (_: e: e.actual != e.expected) expectations;
in
{
  checks.secretsDeployed =
    assert lib.assertMsg (failures == { }) "secrets: ${builtins.toJSON failures}";
    pkgs.runCommand "secrets-deployed" { } "touch $out";
}
