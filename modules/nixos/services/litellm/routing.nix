# Routing policy for LiteLLM: canonical model grouping, provider fallback order,
# and per-group retry rules.
{ lib, models }:
let
  # Map model aliases to their canonical public name so every provider offering
  # the same model (e.g. azure's `claude-opus-5-5` vs claude's `claude-opus-5.5`)
  # joins one LiteLLM model group.
  aliasMap = lib.foldl' (acc: m: acc // (lib.genAttrs m.aliases (_: m.model))) { } models;

  canonicalName = name: aliasMap.${name} or name;

  mkLiteLLMModel = m: {
    _tier = m.provider;
    model_name = canonicalName m.model;
    model_info = m.litellmModelInfo // {
      access_groups = m.tags;
    };
    litellm_params = m.litellmParams;
  };

  # Expand a registry entry into one or more LiteLLM deployments.
  expandModel =
    m:
    let
      base = mkLiteLLMModel m;
    in
    if m.provider == "claude" then
      [
        (base // { _tier = "claude-oauth"; })
        (
          base
          // {
            _tier = "claude-api";
            litellm_params = base.litellm_params // {
              api_key = "os.environ/ANTHROPIC_API_KEY";
            };
          }
        )
      ]
    else
      [ base ]
      # Keep the qualified route plan-only; the ordinary Gemini name can fall back.
      ++ lib.optional (m.provider == "google-ai-plan") (
        base // { model_name = canonicalName (lib.removePrefix "google-ai-plan/" m.model); }
      );

  # Provider priority when multiple deployments share a model_name (lower `order`
  # is tried first in LiteLLM): subscriptions/quotas before metered APIs.
  tierOrder = [
    "google-ai-plan"
    "antigravity"
    "claude-oauth"
    "claude-api"
    "github"
    "google"
    "azure"
  ];
  tierRank =
    tier:
    let
      idx = lib.lists.findFirstIndex (t: t == tier) null tierOrder;
    in
    if idx != null then idx else builtins.length tierOrder;

  # Group by model_name; assign 1-based `order` only when a group has >1 entry.
  modelList = lib.concatMap (
    group:
    let
      sorted = lib.sort (a: b: tierRank a._tier < tierRank b._tier) group;
      stripTier = entry: builtins.removeAttrs entry [ "_tier" ];
    in
    if builtins.length sorted == 1 then
      map stripTier sorted
    else
      lib.imap1 (
        order: entry:
        (stripTier entry)
        // {
          litellm_params = entry.litellm_params // {
            inherit order;
          };
        }
      ) sorted
  ) (builtins.attrValues (builtins.groupBy (m: m.model_name) (lib.concatMap expandModel models)));

  retryPolicy = {
    BadRequestErrorRetries = 0;
    NotFoundErrorRetries = 0;
    ContentPolicyViolationErrorRetries = 0;
    RateLimitErrorRetries = 1;
    TimeoutErrorRetries = 1;
    InternalServerErrorRetries = 1;
    ServiceUnavailableErrorRetries = 1;
  };

  # Group policies replace, rather than merge with, the shared policy in LiteLLM.
  modelGroupRetryPolicies =
    lib.genAttrs (map (model: model.model_name) (
      builtins.filter (model: model.model_info.mode == "image_generation") modelList
    )) (_: retryPolicy // { TimeoutErrorRetries = 0; })
    //
      lib.genAttrs
        (map (model: model.model_name) (
          # Antigravity 403/429s are terminal or locally quarantined by the hook;
          # the router must not retry them. Only qualified routes (litellm_params
          # model `antigravity/<name>`); image_generation keeps its own policy.
          builtins.filter (
            model:
            lib.hasPrefix "antigravity/" (model.litellm_params.model or "")
            && model.model_info.mode != "image_generation"
          ) modelList
        ))
        (
          _:
          retryPolicy
          // {
            RateLimitErrorRetries = 0;
            TimeoutErrorRetries = 0;
          }
        );
in
{
  inherit
    aliasMap
    modelGroupRetryPolicies
    modelList
    retryPolicy
    ;
}
