{ lib, agents }:
let
  commonProfile = {
    composer.shape = "band";
    personality = "pragmatic";

    modelRoles.web = "web/exa";

    statusLine.preset = "full";
    tools.approvalMode = "yolo";
    isolation.backend = "auto";
    secrets.enabled = "on";
    task = {
      batch = true;
      maxConcurrency = 8;
      isolation = {
        enabled = true;
        merge = "patch";
      };
      agentAdvisor.task = "off";
      showResolvedModelBadge = true;
    };
    skills = {
      enabled = true;
      enableSkillCommands = true;
      enableClaudeProject = true;
      enablePiUser = false;
      enablePiProject = true;
      enableAgentsUser = false;
      enableAgentsProject = true;
      customDirectories = agents.skillRoots;
    };
    advisor = {
      enabled = false;
      syncBacklog = "off";
    };
    memory.backend = "off";
    autolearn = {
      enabled = false;
      autoContinue = false;
    };
    github.enabled = true;
    share.store = "gist";
    compaction = {
      enabled = true;
      methodOrder = [
        "snapcompact"
        "remote"
        "soft"
      ];
      midTurnEnabled = true;
      autoContinue = true;
    };
  };

  dendroProfile = import ./dendro.nix { inherit lib agents; };

  familyProfileOverrides = {
    china = import ./china.nix;
    private = import ./private.nix;
  };
in
builtins.mapAttrs
  (
    _name: profile:
    profile
    // {
      # Deep merge so profile model roles add to the shared web role.
      "config.yml" = lib.recursiveUpdate commonProfile profile."config.yml";
    }
  )
  (
    {
      dendro = dendroProfile;
      github-copilot."config.yml" = import ./github-copilot.nix;
    }
    // builtins.mapAttrs (
      _name: settings:
      dendroProfile
      // {
        "config.yml" = dendroProfile."config.yml" // settings;
      }
    ) familyProfileOverrides
  )
