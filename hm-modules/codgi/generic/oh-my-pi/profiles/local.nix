{
  "config.yml" = {
    defaultThinkingLevel = "high";
    modelRoles = {
      default = "thor/gemini-4-neon:xhigh";
      smol = "thor/claude-haiku-5.5:medium";
      task = "thor/gpt-6.2-sol:high";
      slow = "thor/gpt-6.2-astra:xhigh";
      plan = "thor/claude-opus-5.5:xhigh";
      advisor = "thor/gpt-6.2-astra:high";
      vision = "thor/gpt-6.1-terra:medium";
      designer = "thor/claude-opus-5.5:high";
      commit = "thor/gpt-6-luna:low";
      tiny = "thor/gpt-6-luna:low";
    };
    modelProviderOrder = [ "thor" ];
  };
  "models.yml".providers.thor = {
    baseUrl = "http://localhost:5120/v1";
    auth = "none";
    api = "openai-responses";
    discovery.type = "proxy";
    compat.supportsReasoningEffort = true;
  };
}
