{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}@args:
let
  agents = import ../agents.nix args;
  configDir = ".gemini/config";
  home = config.home.homeDirectory;

  # Remote servers take `serverUrl`; a disabled server stays listed with `disabled`.
  mkMcpServer =
    name: server:
    lib.hm.mcp.transformMcpServer {
      inherit server;
      exclude = [
        "enabled"
        "url"
      ];
      extraTransforms = [ (lib.hm.mcp.wrapEnvFilesCommand { inherit pkgs name; }) ];
    }
    // lib.optionalAttrs (server.url != null) { serverUrl = server.url; }
    // lib.optionalAttrs (server.enabled == false) { disabled = true; };

  # Antigravity writes to these files, so merge instead of linking a store file.
  json5Python = pkgs.python3.withPackages (pythonPackages: [ pythonPackages.json5 ]);
  mergeJson = path: settings: ''
    ${lib.getExe json5Python} ${./merge-json.py} ${lib.escapeShellArg path} ${
      (pkgs.formats.json { }).generate "antigravity-${baseNameOf path}" settings
    }
  '';
in
{
  inherit configDir mergeJson;

  common = {
    home.packages = [ pkgs.llm-agents.agent-browser ];
    home.file = lib.mapAttrs' (
      name: source: lib.nameValuePair "${configDir}/skills/${name}" { inherit source; }
    ) agents.skills;
    home.activation.antigravityMcpSettings = lib.mkIf config.codgician.codgi.mcp.enable (
      lib.hm.dag.entryAfter [ "linkGeneration" ] (
        mergeJson "${home}/${configDir}/mcp_config.json" {
          mcpServers = lib.mapAttrs mkMcpServer config.programs.mcp.servers;
        }
      )
    );
  };
}
