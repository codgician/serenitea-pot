{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}@args:
let
  cfg = config.codgician.codgi.antigravity-cli;
  agents = import ../agents.nix args;
  antigravity = import ./shared.nix args;
  home = config.home.homeDirectory;
  inherit (antigravity) configDir mergeJson;
  herdrHook = "${configDir}/hooks/herdr-agent-state.sh";

  cliSettings = {
    showFeedbackSurvey = false;
    # Override CLI 1.5.7+'s default "auto" mode, which forces the terminal sandbox on.
    agentMode = "";
    enableTerminalSandbox = false;
    toolPermission = "always-proceed";
    allowNonWorkspaceAccess = true;
    permissions.deny = [
      "read_file(/run/secrets)"
    ];
  };

  # PreInvocation takes a flat handler list; herdr owns the `herdr` block.
  herdrSettings.herdr.PreInvocation = [
    {
      type = "command";
      command = "bash '${home}/${herdrHook}' session";
      timeout = 10;
    }
  ];
in
{
  options.codgician.codgi.antigravity-cli = {
    enable = lib.mkEnableOption "Antigravity CLI (agy)";
    package = lib.mkPackageOption pkgs [ "llm-agents" "antigravity-cli" ] { };
  };

  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      antigravity.common
      {
        home.packages = [ cfg.package ];
        home.file.${herdrHook} = lib.mkIf agents.herdr.enable (agents.herdr.hookFile "antigravity_cli");
        home.activation.antigravityCliSettings = lib.hm.dag.entryAfter [ "linkGeneration" ] (
          mergeJson "${home}/.gemini/antigravity-cli/settings.json" cliSettings
          + lib.optionalString agents.herdr.enable (mergeJson "${home}/${configDir}/hooks.json" herdrSettings)
        );
      }
    ]
  );
}
