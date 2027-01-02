{
  defaultThinkingLevel = "high";
  enabledModels = [
    "dendro/deepseek-v4-flash"
    "dendro/deepseek-v4-pro"
    "dendro/minimax-m3.1-flash"
    "dendro/glm-5.3-flash"
  ];
  modelRoles = {
    default = "dendro/glm-5.3-flash:high";
    smol = "dendro/deepseek-v4-flash:low";
    task = "dendro/deepseek-v4-flash:high";
    slow = "dendro/deepseek-v4-pro:high";
    plan = "dendro/glm-5.3-flash:high";
    advisor = "dendro/minimax-m3.1-flash";
    vision = "dendro/deepseek-v4-pro:high";
    designer = "dendro/deepseek-v4-pro:high";
    commit = "dendro/minimax-m3.1-flash";
    tiny = "dendro/deepseek-v4-flash:low";
  };
}
