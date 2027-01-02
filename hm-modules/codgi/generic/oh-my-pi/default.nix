{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}@args:
let
  cfg = config.codgician.codgi.oh-my-pi;
  inherit (lib) types;
  agents = import ../agents.nix args;

  yamlFormat = pkgs.formats.yaml { };

  profiles = import ./profiles { inherit lib agents; };

  # Initial values omp owns afterwards: the setup wizard advances
  # setupVersion itself, so it is seeded once and never reasserted.
  initialSettings = yamlFormat.generate "omp-initial-config.yml" { setupVersion = 3; };

  # omp persists state (setup progress, model picks, /settings) into
  # config.yml, so it must be a mutable file rather than a store symlink.
  # Each activation deep-merges: initial values < omp's writes < Nix settings.
  mkConfigActivation = name: agentDir: ''
    ompConfig=${lib.escapeShellArg "${config.home.homeDirectory}/${agentDir}/config.yml"}
    ompInputs=(${initialSettings})
    if [[ -L "$ompConfig" ]]; then
      run rm -f "$ompConfig"
    elif [[ -s "$ompConfig" ]]; then
      ompInputs+=("$ompConfig")
    fi
    ompInputs+=(${yamlFormat.generate "omp-${name}-config.yml" profiles.${name}."config.yml"})
    # A regular file, not <(...) or stdin: on macOS, coreutils' install refuses
    # to copy from those, which aborts the rest of the activation.
    ompMerged=$(mktemp)
    ${lib.getExe pkgs.yq-go} eval-all '. as $item ireduce ({}; . * $item)' "''${ompInputs[@]}" > "$ompMerged"
    run ${pkgs.coreutils}/bin/install -D -m 644 "$ompMerged" "$ompConfig"
    rm -f "$ompMerged"
  '';

  mkProfileFiles =
    name: agentDir:
    lib.mapAttrs' (
      file: settings:
      lib.nameValuePair "${agentDir}/${file}" {
        source = yamlFormat.generate "omp-${name}-${file}" settings;
        force = true;
      }
    ) (removeAttrs profiles.${name} [ "config.yml" ])
    // {
      "${agentDir}/AGENTS.md" = {
        text = ''
          # Environment

          ${cfg.context}'';
        force = true;
      };
      "${agentDir}/RULES.md" = {
        text = ''
          # Git commits

          Never add `Co-Authored-By`, `Generated-By`, or other AI or Oh My Pi attribution to commit messages.
          Use the user's configured Git author and committer identity unchanged.

          # Packages

          On this Nix-managed system, use `nix run` or `nix shell` for one-off tools; never install packages imperatively.
        '';
        force = true;
      };
    }
    // lib.optionalAttrs agents.herdr.enable {
      "${agentDir}/extensions/herdr-omp-agent-state.ts".source = agents.herdr.extension "omp";
    };
in
{
  options.codgician.codgi.oh-my-pi = {
    enable = lib.mkEnableOption "oh-my-pi (omp)";

    package = lib.mkPackageOption pkgs [ "nur" "repos" "codgician" "oh-my-pi-bin" ] { };

    defaultProfile = lib.mkOption {
      type = types.enum (builtins.attrNames profiles);
      default = "dendro";
      description = ''
        The oh-my-pi profile selected when no explicit --profile is given.
      '';
    };

    context = lib.mkOption {
      type = types.lines;
      description = ''
        Facts about this machine for the Environment section of the generated
        AGENTS.md. The Nix baseline is always present; other modules append
        machine-specific context.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    codgician.codgi.oh-my-pi.context = lib.mkBefore ''
      This system is managed by Nix on `${pkgs.stdenv.hostPlatform.system}`.
      Prefer an existing project development environment. For a new persistent project environment, use a flake dev shell with direnv only when the user requests it.
    '';

    codgician.secrets = {
      files = [ "litellm-user-api-key" ];
      templates."omp-env".content = ref: ''
        EXA_API_KEY=${ref "exa-api-key"}
      '';
    };

    home.packages = [ cfg.package ];
    home.file = {
      ".omp/.env" = {
        source = config.lib.file.mkOutOfStoreSymlink osConfig.sops.templates."omp-env".path;
        force = true;
      };
    }
    // mkProfileFiles cfg.defaultProfile ".omp/agent"
    // lib.concatMapAttrs (name: _profile: mkProfileFiles name ".omp/profiles/${name}/agent") profiles;

    home.activation.ompConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] (
      mkConfigActivation cfg.defaultProfile ".omp/agent"
      + lib.concatMapStrings (name: mkConfigActivation name ".omp/profiles/${name}/agent") (
        builtins.attrNames profiles
      )
    );
  };
}
