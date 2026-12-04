{
  config,
  lib,
  pkgs,
  ...
}:
let
  flakePath = lib.codgician.rootDir + "/flake.nix";
  substituters = (import flakePath).nixConfig.extra-substituters;
  trusted-public-keys = (import flakePath).nixConfig.extra-trusted-public-keys;
in
{
  options.codgician.nix.package = lib.mkPackageOption pkgs "nix" {
    default = [
      "nixVersions"
      "latest"
    ];
  };

  config = lib.mkMerge [
    (lib.mkIf config.codgician.secrets.enable {
      sops.secrets."github-access-token" = { };
      sops.templates."nix-access-tokens" = {
        # Also read by the user's nix client, not only the root daemon.
        owner = lib.mkIf config.codgician.users.codgi.enable "codgi";
        content = ''
          access-tokens = github.com=${config.sops.placeholder."github-access-token"}
        '';
      };
    })

    {
      nix = {
        inherit (config.codgician.nix) package;

        # Nix garbage collection
        gc = {
          automatic = true;
          options = "--delete-older-than 7d";
        };

        extraOptions = ''
          fallback = true
          experimental-features = nix-command flakes
          accept-flake-config = true
        ''
        + (lib.optionalString config.codgician.secrets.enable ''
          !include ${config.sops.templates."nix-access-tokens".path}
        '');
        optimise.automatic = true;
        settings = {
          inherit trusted-public-keys;
          substituters =
            (lib.optionals config.codgician.system.common.inChina [
              "https://mirrors.tuna.tsinghua.edu.cn/nix-channels/store?priority=10"
            ])
            ++ substituters;
          extra-nix-path = "nixpkgs=flake:nixpkgs";
        };
      };

      environment.systemPackages = with pkgs; [
        nix-eval-jobs
        nix-fast-build
      ];
    }
  ];
}
