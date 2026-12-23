{
  lib,
  pkgs,
  modelLib,
  ...
}:
{
  description = "GitHub Copilot models";
  modelType = modelLib.generatedModelType;
  provider = {
    transformer = modelLib.mkGeneratedModel {
      modelPrefix = "github_copilot";
      extraParams.extra_headers = {
        "User-Agent" = "opencode/${pkgs.llm-agents.opencode.version}";
        "copilot-integration-id" = "vscode-chat";
        "editor-version" = "vscode/${pkgs.vscode.version}";
        "editor-plugin-version" = "";
        "openai-intent" = "";
      };
      tags = [
        "github"
        "remote"
      ];
    };
    models = lib.importJSON ./models.json;
  };
}
