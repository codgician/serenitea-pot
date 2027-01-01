{
  lib,
  modelLib,
  ...
}:
let
  flashEfforts = [
    "minimal"
    "low"
    "medium"
    "high"
  ];
  proEfforts = [
    "low"
    "medium"
    "high"
  ];
  # The same six families google-ai-plan serves. Efforts are the declaration of
  # what may be requested; the hook picks the wire SKU from the live catalog.
  models = {
    gemini-4-helium = flashEfforts ++ [ "xhigh" ];
    gemini-4-hydrogen = proEfforts ++ [ "xhigh" ];
    gemini-4-neon = proEfforts ++ [ "xhigh" ];
    gemini-4-carbon = proEfforts;
    "gemini-3.5-flash-lite" = flashEfforts;
    gemini-flash-lite-latest = flashEfforts;
  };
in
{
  description = "Gemini models billed to the Antigravity subscription";
  modelType = modelLib.generatedModelType;
  provider = {
    transformer =
      name: spec:
      let
        model = modelLib.mkGeneratedModel {
          modelPrefix = "antigravity";
          tags = [
            "antigravity"
            "google"
            "remote"
          ];
          extraParams.allowed_openai_params = [ "reasoning_effort" ];
        } name spec;
      in
      model
      // {
        litellmModelInfo = model.litellmModelInfo // {
          reasoning_effort_levels = spec.reasoningEfforts;
        };
      };
    # Qualified names keep Antigravity out of shared gemini-* groups; request
    # antigravity/<name> to use it. Fallback for ordinary names goes to paid google/.
    models = lib.mapAttrs' (
      name: reasoningEfforts:
      lib.nameValuePair "antigravity/${name}" {
        path = name;
        inherit reasoningEfforts;
        cost = {
          input = 0;
          output = 0;
          cacheRead = 0;
          cacheWrite = 0;
        };
        supports = [
          "vision"
          "reasoning"
          "toolCalls"
          "parallelToolCalls"
          "structuredOutputs"
        ];
      }
    ) models;
  };
}
