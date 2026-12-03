{
  defaultThinkingLevel = "high";
  modelRoles = {
    default = "github-copilot/gemini-4-neon-1m:xhigh";
    smol = "github-copilot/gpt-6-luna:medium";
    task = "github-copilot/gpt-6.2-sol:high";
    slow = "github-copilot/gpt-6.2-astra:xhigh";
    plan = "github-copilot/gemini-4-neon-1m:xhigh";
    advisor = "github-copilot/gpt-6.2-astra:high";
    vision = "github-copilot/gpt-6.1-terra:medium";
    designer = "github-copilot/gemini-4-neon-1m:xhigh";
    commit = "github-copilot/gpt-6-luna:low";
    tiny = "github-copilot/gpt-6-luna:low";
  };
  modelProviderOrder = [ "github-copilot" ];
}
