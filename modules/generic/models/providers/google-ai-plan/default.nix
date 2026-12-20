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
  # Plan tokens cannot call models.list. These are the per-user-quota models,
  # not the paid Gemini Developer API inventory.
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
  description = "Gemini models billed to Google AI Ultra plan quota";
  modelType = modelLib.generatedModelType;
  provider = {
    transformer =
      name: spec:
      let
        model = modelLib.mkGeneratedModel {
          modelPrefix = "google-ai-plan";
          tags = [
            "google-ai-plan"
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
    # Distinct public names keep a refused subscription turn out of paid model groups.
    models = lib.mapAttrs' (
      path: reasoningEfforts:
      lib.nameValuePair "google-ai-plan/${path}" {
        inherit path reasoningEfforts;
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
