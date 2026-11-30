{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.codgician.codgi.ssh;
  pubKeys = import (lib.codgician.secretsDir + "/pubkeys.nix");
  # Host name -> domain suffix.
  mkHosts = attrs: lib.mapAttrs (name: domain: { hostname = "${name}.${domain}"; } // attrs);
  trusted = {
    user = "codgi";
    ForwardAgent = true;
  };
in
{
  options.codgician.codgi.ssh.enable = lib.mkEnableOption "Ssh user configurations.";

  config = lib.mkIf cfg.enable {
    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;
      extraConfig = ''
        IdentityFile ~/.ssh/id_ed25519
      ''
      + lib.optionalString pkgs.stdenvNoCC.hostPlatform.isDarwin ''
        IgnoreUnknown UseKeychain
        UseKeychain yes
      '';
      settings = {
        "*".addKeysToAgent = "yes";
      }
      // mkHosts trusted {
        lumine = lib.codgician.zone;
        xianyun = lib.codgician.zone;
        fischl = "lan";
        focalors = "lan";
        nahida = "lan";
        paimon = "lan";
        sandrone = "lan";
        zibai = "cdu";
      }
      // mkHosts { user = "codgi"; } {
        furina = "lan";
        odette = "lan";
        raiden-ei = "lan";
      }
      // mkHosts { user = "root"; } {
        lumidouce = "lan";
        qiaoying = "cdu";
      };
    };

    # gcr-ssh-agent only preloads keys with matching ~/.ssh/*.pub files
    # (entries without a corresponding private key are silently skipped).
    home.file = {
      ".ssh/id_ed25519.pub" = {
        text = "${builtins.elemAt pubKeys.users.codgi 0}\n";
        force = true;
      };
      ".ssh/work_ed25519.pub" = {
        text = "${builtins.elemAt pubKeys.users.shijiazhang 0}\n";
        force = true;
      };
    };

    # macOS: load any SSH keys already saved to the login Keychain at
    # activation time, so the native ssh-agent has them without a prompt.
    # First-ever save still happens on first interactive use (or once via
    # `ssh-add --apple-use-keychain ~/.ssh/id_ed25519`). Idempotent.
    home.activation.sshLoadKeychain = lib.mkIf pkgs.stdenvNoCC.hostPlatform.isDarwin (
      lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        if [ -f "$HOME/.ssh/id_ed25519" ]; then
          run /usr/bin/ssh-add --apple-load-keychain 2>/dev/null || true
        fi
      ''
    );
  };
}
