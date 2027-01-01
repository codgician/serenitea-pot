{
  config,
  lib,
  pkgs,
  ...
}:
let
  serviceName = "litellm";
  user = serviceName;
  group = serviceName;
  uid = config.users.users.${user}.uid;
  cfg = config.codgician.services.litellm;
  # The backend decides which unit runs the proxy.
  unit = if isContainer then "podman-${serviceName}" else serviceName;
  db = config.codgician.services.postgresql.databases.${serviceName}.result;
  authelia = config.codgician.services.authelia.instances.main.url;
  domain = "dendro.${lib.codgician.zone}";
  types = lib.types;
  defaultStateDir = "/var/lib/${serviceName}";
  hooksDir = ./hooks;
  favicon =
    (pkgs.fetchurl {
      url = "https://media.githubusercontent.com/media/codgician/assets/f541d8f18215690ed7b7bbc3b97aa54c6ef2f51e/images/dendro/logo.png";
      sha256 = "sha256-XSikOX3CM4VvwzWkRsETYBLha2VgUHh5m/uxTzm2UQI=";
    }).outPath;
  containerHome = "/var/lib/${serviceName}-podman";
  containerStorageConfig = (pkgs.formats.toml { }).generate "litellm-storage.conf" {
    storage = {
      driver = "overlay";
      graphroot = "${containerHome}/.local/share/containers/storage";
      runroot = "/run/user/${builtins.toString uid}/containers";
      # Shift image ownership at mount time instead of copying it up on ZFS.
      options.overlay.mount_program = lib.getExe pkgs.fuse-overlayfs;
    };
  };

  routing = import ./routing.nix {
    inherit lib;
    models = config.codgician.models.all;
  };
  # Cap upstream wait. Reverse proxy gets a margin so LiteLLM trips first.
  requestTimeout = 600;
  reverseProxyTimeout = requestTimeout + 30;

  # LiteLLM config
  settings = {
    general_settings = {
      # enable_jwt_auth = true;
      disable_env_credential_login = true;
      store_model_in_db = true;
      store_prompts_in_spend_logs = true;
      maximum_spend_logs_retention_period = "30d";
      maximum_spend_logs_retention_interval = "1d";
      maximum_spend_logs_cleanup_cron = "0 16 * * *";
      user_api_key_cache_ttl = "300";
    };
    litellm_settings = {
      cache = true;
      enable_redis_auth_cache = true;
      enable_caching_on_provider_specific_optional_params = true;
      enable_anthropic_prompt_caching = true;
      cache_params = {
        type = "redis";
        namespace = "litellm.caching.caching";
        ttl = "60";
      };
      callbacks = [ "claude_oauth_hook.proxy_handler_instance" ];
      drop_params = true;
      modify_params = true;
      # Normalize request names before the router stamps spend metadata.
      model_alias_map = routing.aliasMap;
      request_timeout = requestTimeout;
      stream = true;
      # @compass antigravity-explicit-only
      custom_provider_map = [
        {
          provider = "google-ai-plan";
          custom_handler = "google_ai_plan_provider.handler";
        }
        {
          provider = "antigravity";
          custom_handler = "antigravity_provider.handler";
        }
      ];
    };
    router_settings = {
      # Keep aliases discoverable in /v1/models.
      model_group_alias = routing.aliasMap;
      # Anthropic reports exhausted credits as HTTP 400; allow the next order.
      fallback_on_unsupported_params = true;
      num_retries = 1;
      retry_policy = routing.retryPolicy;
      model_group_retry_policy = routing.modelGroupRetryPolicies;
    };
    model_list = routing.modelList;
  };

  # agy's User-Agent; Blaze embeds the changelist (cl) in the agy binary.
  # `lib.getExe` is a wrapper script; the changelist lives in the wrapped binary.
  antigravityUserAgentEnv =
    let
      agy = pkgs.llm-agents.antigravity-cli;
      agyBinary = "${agy}/bin/.agy-wrapped";
    in
    with pkgs.stdenv.hostPlatform.go;
    pkgs.runCommand "antigravity-user-agent.env" { } ''
      cl=$(grep -a -o -E 'changelist [0-9]+ with baseline' ${agyBinary} | head -n 1 | cut -d ' ' -f 2)
      [[ $cl =~ ^[0-9]+$ ]] || { echo "no changelist in ${agyBinary}" >&2; exit 1; }
      echo "ANTIGRAVITY_USER_AGENT=antigravity/cli/${agy.version} (aidev_client; os_type=${GOOS}; arch=${GOARCH}; cl=$cl; auth_method=consumer)" > $out
    '';

  # The container reaches Redis and PostgreSQL through sockets mounted from the host.
  redisSocketPath = config.codgician.services.redis.instances.${serviceName}.result.socket;

  # Where the hooks and the token directories are, as the server sees them
  isContainer = cfg.backend == "container";
  hooksPath = if isContainer then "/" else "${hooksDir}";
  tokenDir = if isContainer then "/config" else cfg.stateDir;

  # Environment variables
  environment = {
    "PYTHONPATH" = hooksPath;
    "GITHUB_COPILOT_CLIENT_ID" = "Ov23li8tweQw6odWQebz";
    "GITHUB_COPILOT_USER_AGENT" = "opencode/${pkgs.llm-agents.opencode.version}";
    "GITHUB_COPILOT_INTEGRATION_ID" = "";
    "GITHUB_COPILOT_EDITOR_VERSION" = "";
    "GITHUB_COPILOT_EDITOR_PLUGIN_VERSION" = "";
    "GITHUB_COPILOT_API_VERSION" = "2026-06-01";
    "GITHUB_COPILOT_OPENAI_INTENT" = "conversation-edits";
    "AUTO_REDIRECT_UI_LOGIN_TO_SSO" = "True";
    "DO_NOT_TRACK" = "True";
    "GITHUB_COPILOT_TOKEN_DIR" = "${tokenDir}/github";
    "CHATGPT_TOKEN_DIR" = "${tokenDir}/chatgpt";
    "XAI_OAUTH_TOKEN_DIR" = "${tokenDir}/xai";
    "ANTIGRAVITY_TOKEN_DIR" = "${tokenDir}/antigravity";
    "REDIS_URL" = "unix://${redisSocketPath}";
    GOOGLE_AI_PLAN_TOKEN_DIR = "${tokenDir}/google-ai-plan";
    # @compass antigravity-explicit-only
    GOOGLE_AI_PLAN_USER_AGENT = "openclaw/${pkgs.llm-agents.openclaw.version}";
  }
  // lib.optionalAttrs cfg.adminUi.enable {
    PGHOST = db.host; # Hack for prisma to connect postgres with unix socket
    # Prisma reads the socket from `?host=`; litellm's psycopg migration lock strips
    # that param, so also encode the socket dir as the URI host for libpq.
    DATABASE_URL = "postgres://${db.username}@${
      builtins.replaceStrings [ "/" ] [ "%2F" ] db.host
    }/${db.database}?host=${db.host}";
  }
  // lib.optionalAttrs cfg.adminUi.authelia.enable {
    PROXY_BASE_URL = cfg.url;
    GENERIC_CLIENT_ID = "dendro";
    # GENERIC_CLIENT_SECRET in environment file
    GENERIC_AUTHORIZATION_ENDPOINT = "${authelia}/api/oidc/authorization";
    GENERIC_TOKEN_ENDPOINT = "${authelia}/api/oidc/token";
    GENERIC_USERINFO_ENDPOINT = "${authelia}/api/oidc/userinfo";
    GENERIC_INCLUDE_CLIENT_ID = "true";
    # GENERIC_CLIENT_USE_PKCE = "true"; problematic with authelia
    GENERIC_SCOPE = "openid email profile groups";
    GENERIC_USER_ROLE_ATTRIBUTE = "groups";
  };
in
{
  options.codgician.services.litellm = {
    enable = lib.mkEnableOption "LiteLLM proxy";

    backend = lib.mkOption {
      type = lib.types.enum [
        "nixpkgs"
        "container"
      ];
      default = "nixpkgs";
      description = ''
        Backend to use for deploying ${serviceName}.
      '';
    };

    package = lib.mkPackageOption pkgs "litellm" {
      extraDescription = "Used by the `nixpkgs` backend.";
    };

    host = lib.mkOption {
      type = types.str;
      default = "127.0.0.1";
      description = ''
        Host for ${serviceName} to listen on.
      '';
    };

    port = lib.mkOption {
      type = types.port;
      default = 5483;
      description = ''
        Port for ${serviceName} to listen on.
      '';
    };

    stateDir = lib.mkOption {
      type = types.path;
      default = defaultStateDir;
      description = ''
        Directory for ${serviceName} to store state data.
      '';
    };

    adminUi = {
      enable = lib.mkEnableOption "${serviceName} Admin UI";

      authelia.enable = lib.mkEnableOption "Authelia";
    };

    url = lib.mkOption {
      type = types.str;
      default = "https://${domain}";
      readOnly = true;
      description = "Where every host reaches ${serviceName}.";
    };

    image = lib.mkOption {
      type = lib.types.str;
      # @compass litellm-from-own-fork
      default = "ghcr.io/codgician/litellm:my";
      description = "Container image used by the `container` backend.";
    };
  };

  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      codgician.services.nginx.reverseProxies.litellm.proxyPass =
        "http://${cfg.host}:${toString cfg.port}";

      # Ensure litellm user is created
      codgician.users.${serviceName}.enable = true;

      codgician.services.redis.instances.${serviceName}.request = {
        units = [ unit ];
        inherit user;
      };

      # Make Redis runtime directory traversable for container with user namespace
      systemd.services."redis-${serviceName}".serviceConfig.RuntimeDirectoryMode = lib.mkForce "0755";

      # Ensure state directory exists (for custom paths)
      systemd.tmpfiles.rules = lib.mkIf (cfg.stateDir != defaultStateDir) [
        "d ${cfg.stateDir} 0700 ${user} ${group} -"
      ];

      # Persist default data directory
      codgician.system.impermanence.extraItems = lib.mkIf (cfg.stateDir == defaultStateDir) [
        {
          type = "directory";
          path = cfg.stateDir;
          inherit user group;
        }
      ];

      sops = {
        secrets = lib.genAttrs [
          "litellm-master-key"
          "litellm-oidc-client-secret"
          "litellm-proxy-admin-id"
          "litellm-ui-password"
          "azure-akasha-api-key"
          "gemini-api-key"
          "google-ai-plan-oauth-client-id"
          "google-ai-plan-oauth-client-secret"
          "antigravity-oauth-client-id"
          "antigravity-oauth-client-secret"
          "deepseek-api-key"
          "nvidia-nim-api-key"
          "vllm-api-key"
          "anthropic-api-key"
          "claude-code-oauth-token"
        ] (_: { });
        templates."litellm-env".content = ''
          LITELLM_MASTER_KEY=${config.sops.placeholder."litellm-master-key"}
          GENERIC_CLIENT_SECRET=${config.sops.placeholder."litellm-oidc-client-secret"}
          PROXY_ADMIN_ID=${config.sops.placeholder."litellm-proxy-admin-id"}
          UI_USERNAME=${config.sops.placeholder."litellm-proxy-admin-id"}
          UI_PASSWORD=${config.sops.placeholder."litellm-ui-password"}
          AZURE_AKASHA_API_KEY=${config.sops.placeholder."azure-akasha-api-key"}
          GEMINI_API_KEY=${config.sops.placeholder."gemini-api-key"}
          GOOGLE_AI_PLAN_OAUTH_CLIENT_ID=${config.sops.placeholder."google-ai-plan-oauth-client-id"}
          GOOGLE_AI_PLAN_OAUTH_CLIENT_SECRET=${config.sops.placeholder."google-ai-plan-oauth-client-secret"}
          ANTIGRAVITY_OAUTH_CLIENT_ID=${config.sops.placeholder."antigravity-oauth-client-id"}
          ANTIGRAVITY_OAUTH_CLIENT_SECRET=${config.sops.placeholder."antigravity-oauth-client-secret"}
          DEEPSEEK_API_KEY=${config.sops.placeholder."deepseek-api-key"}
          NVIDIA_NIM_API_KEY=${config.sops.placeholder."nvidia-nim-api-key"}
          HOSTED_VLLM_API_KEY=${config.sops.placeholder."vllm-api-key"}
          ANTHROPIC_API_KEY=${config.sops.placeholder."anthropic-api-key"}
          CLAUDE_CODE_OAUTH_TOKEN=${config.sops.placeholder."claude-code-oauth-token"}
        '';
      };
    })

    # Nixpkgs backend
    (lib.mkIf (cfg.enable && cfg.backend == "nixpkgs") {
      services.litellm = {
        enable = true;
        inherit (cfg)
          host
          port
          stateDir
          package
          ;
        environmentFile = config.sops.templates."litellm-env".path;
        inherit environment settings;
      };

      systemd.services.litellm.serviceConfig = {
        # Disable dynamic user
        DynamicUser = lib.mkForce false;
        User = user;
        Group = group;
        EnvironmentFile = [ antigravityUserAgentEnv ];
      };

      sops.templates."litellm-env".restartUnits = [ "litellm.service" ];
    })

    # Container backend
    (lib.mkIf (cfg.enable && cfg.backend == "container") {
      codgician.users.${serviceName}.home = containerHome;
      users.users.${user} = {
        autoSubUidGidRange = true;
        linger = true;
      };

      sops.templates."litellm-env" = {
        owner = user;
        inherit group;
        mode = "0400";
        restartUnits = [ "podman-${serviceName}.service" ];
      };

      systemd.tmpfiles.rules = [
        "d ${containerHome} 0700 ${user} ${group} -"
        "d ${containerHome}/.config 0700 ${user} ${group} -"
        "d ${containerHome}/.config/containers 0700 ${user} ${group} -"
        "L+ ${containerHome}/.config/containers/storage.conf - - - - ${containerStorageConfig}"
      ];

      systemd.services."podman-${serviceName}" = {
        environment.XDG_RUNTIME_DIR = "/run/user/${builtins.toString uid}";
        # `pull = "newer"` on a floating tag leaves the previous image untagged.
        serviceConfig.ExecStartPost = "-${lib.getExe config.virtualisation.podman.package} image prune -f";
        requires = [ "user@${builtins.toString uid}.service" ];
        after = [ "user@${builtins.toString uid}.service" ];
      };

      virtualisation.oci-containers.containers.${serviceName} = {
        autoStart = true;
        inherit (cfg) image;
        podman.user = user;
        pull = "newer";
        capabilities.ALL = false;
        # Match the image's non-root application user, not its mutable default.
        user = "65532:65532";
        volumes = [
          "${(pkgs.formats.yaml { }).generate "config.yaml" settings}:/config.yaml:ro"
          "${hooksDir}/claude_oauth_hook.py:/claude_oauth_hook.py:ro"
          "${hooksDir}/google_ai_plan_provider.py:/google_ai_plan_provider.py:ro"
          "${hooksDir}/antigravity_provider.py:/antigravity_provider.py:ro"
          "${cfg.stateDir}:/config"
          "${dirOf redisSocketPath}:${dirOf redisSocketPath}:ro"
        ]
        ++ lib.optional cfg.adminUi.enable "${db.host}:${db.host}:ro";
        extraOptions = [
          "--net=host"
          # Keep the host identity for state and Unix-socket peer credentials.
          "--userns=keep-id:uid=65532,gid=65532"
          "--security-opt=no-new-privileges"
        ];
        cmd = [
          "--port=${toString cfg.port}"
          "--host=${cfg.host}"
          "--config"
          "/config.yaml"
        ];
        inherit environment;
        environmentFiles = [
          config.sops.templates."litellm-env".path
          antigravityUserAgentEnv
        ];
      };
    })

    # PostgreSQL backs the Admin UI
    (lib.mkIf (cfg.enable && cfg.adminUi.enable) {
      codgician.services.postgresql.databases.${serviceName}.request.units = [ unit ];
    })

    {
      codgician.services.nginx.reverseProxies.litellm.domains = [ domain ];
      codgician.services.nginx.reverseProxies.litellm.locations =
        let
          inherit (lib.codgician) mkNginxLocationForStaticFile;
          faviconIco = lib.codgician.convertImage pkgs favicon {
            args = "-background transparent -define icon:auto-resize=16,24,32,48,64,72,96,128,256";
            outName = "favicon.ico";
          };
        in
        {
          # Align nginx timeouts with LiteLLM's request_timeout (plus margin).
          "/".extraConfig = ''
            # Allow OpenAI's documented 512 MB vision request payloads.
            client_max_body_size 512M;
            proxy_connect_timeout ${builtins.toString reverseProxyTimeout}s;
            proxy_send_timeout ${builtins.toString reverseProxyTimeout}s;
            proxy_read_timeout ${builtins.toString reverseProxyTimeout}s;
          '';
        }
        // lib.optionalAttrs cfg.enable {
          "= /favicon.png" = mkNginxLocationForStaticFile favicon;
          "= /swagger/favicon.ico" = mkNginxLocationForStaticFile faviconIco;
          "= /swagger/favicon.png" = mkNginxLocationForStaticFile favicon;
          "= /ui/favicon.ico" = mkNginxLocationForStaticFile faviconIco;
        };
    }
  ];
}
