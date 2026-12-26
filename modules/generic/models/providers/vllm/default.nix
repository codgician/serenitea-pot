{ lib, modelLib, ... }:
let
  inherit (lib) mkOption types;
in
{
  description = "Self-hosted vLLM (OpenAI-compatible) models";
  modelType = types.submodule {
    options = modelLib.generatedOptions // {
      apiBase = mkOption {
        type = types.str;
        description = "Base URL of the vLLM-compatible OpenAI endpoint.";
      };
    };
  };
  provider = {
    transformer =
      name: spec:
      modelLib.mkGeneratedModel {
        modelPrefix = "hosted_vllm";
        apiKeyEnv = "HOSTED_VLLM_API_KEY";
        tags = [
          "vllm"
          "local"
        ];
        extraParams.api_base = spec.apiBase;
      } name spec;
    models."muse-glimmer-1.5-30b" = {
      # seppia on paimon
      apiBase = "http://192.168.0.22:8003/v1";
      # @compass agent-window-below-server
      contextWindow = 524288;
      maxInputTokens = 524288;
      maxOutputTokens = 131072;
      supports = [
        "toolCalls"
        "parallelToolCalls"
        "structuredOutputs"
        "vision"
        "reasoning"
      ];
      path = "Muse-Glimmer-1.5-30B-NVFP4-Abliterated";
      reasoningEfforts = [
        "low"
        "medium"
        "high"
        "xhigh"
      ];
    };
  };
}
