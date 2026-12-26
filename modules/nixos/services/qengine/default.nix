{
  config,
  lib,
  pkgs,
  ...
}:
let
  serviceName = "qengine";
  cfg = config.codgician.services.qengine;
  inherit (lib) types;

  defaultDataDir = "/var/lib/qengine";
  modelName = baseNameOf cfg.model;
  port = 8003;
  # QEngine has no API key, so only the gateway reaches this port
  apiPort = 8013;
  metricsPort = 8014;

  refusalDirectionInfo = builtins.toFile "refusal-direction.json" (
    builtins.toJSON {
      name = "no-refusals";
      direction = "difference of means between harmful and harmless prompts";
      effects.intended = "no refusals";
      mode = "project";
    }
  );

  gatewayConfig = pkgs.writeText "qengine-gateway.caddyfile" ''
    {
      admin off
      auto_https off
      persist_config off
    }

    :${toString port} {
      @unauthorized not header Authorization "Bearer {$API_KEY}"
      respond @unauthorized 401
      reverse_proxy 127.0.0.1:${toString apiPort}
    }
  '';

  dashboard = builtins.toFile "qengine-dashboard.json" (builtins.toJSON (import ./dashboard.nix));
in
{
  options.codgician.services.qengine = {
    enable = lib.mkEnableOption "QEngine inference server (container-based)";

    image = lib.mkOption {
      type = types.str;
      default = "ghcr.io/bpx03/qengine:2.7.0@sha256:73e037e761405a46b57f433c18d567bb51d950322ea807ecaa80aaabd2ed10d9";
      description = "Container image of QEngine.";
    };

    model = lib.mkOption {
      type = types.str;
      description = ''
        Hugging Face repository of the model. Its drafter is the repository
        with `-assistant` appended. The part after the slash is its name in
        the API.
      '';
      example = "meta-models/Muse-Glimmer-1.5-30B-INT4";
    };

    refusalDirection = lib.mkOption {
      type = types.nullOr types.path;
      default = null;
      description = ''
        GGUF control vector with the direction of refusals in each layer of
        this model, which QEngine removes from the output of these layers.
        Null leaves the model as published.
      '';
    };

    idleSessionMemory = lib.mkOption {
      type = types.ints.unsigned;
      description = "GiB of RAM for sessions that no longer fit on the GPU.";
      example = 32;
    };

    dataDir = lib.mkOption {
      type = types.path;
      default = defaultDataDir;
      description = "Directory of the downloaded models.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.hardware.nvidia-container-toolkit.enable;
        message = "codgician.services.qengine needs hardware.nvidia-container-toolkit.enable.";
      }
    ];

    # Loads what is there when the Hub is unreachable
    systemd.services."${serviceName}-model" = {
      description = "Download the model of QEngine";
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      path = [ pkgs.python3Packages.huggingface-hub ];
      environment.HF_HOME = "${cfg.dataDir}/.cache";
      script =
        lib.concatMapStrings
          (repo: ''
            hf download --quiet ${lib.escapeShellArg repo} --local-dir ${lib.escapeShellArg "${cfg.dataDir}/${baseNameOf repo}"}
          '')
          [
            cfg.model
            "${cfg.model}-assistant"
          ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        User = serviceName;
        Group = serviceName;
        TimeoutStartSec = "infinity";
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        ReadWritePaths = [ cfg.dataDir ];
        PrivateTmp = true;
      };
    };

    virtualisation.oci-containers.containers.${serviceName} = {
      autoStart = true;
      inherit (cfg) image;
      environment = {
        QE_MODEL = "/models/${modelName}";
        # The most it supports. @compass qengine-idle-sessions
        QE_MAX_SEQS = "32";
        QE_KV_ARCHIVE_GB = toString cfg.idleSessionMemory;
      }
      // lib.optionalAttrs (cfg.refusalDirection != null) {
        QE_STEER = "/steering/refusal.gguf";
      };
      volumes = [
        "${cfg.dataDir}:/models:ro"
      ]
      ++ lib.optionals (cfg.refusalDirection != null) [
        "${cfg.refusalDirection}:/steering/refusal.gguf:ro"
        "${refusalDirectionInfo}:/steering/refusal.gguf.json:ro"
      ];
      ports = [
        "127.0.0.1:${toString apiPort}:8080"
        "127.0.0.1:${toString metricsPort}:9393"
      ];
      extraOptions = [
        "--device=nvidia.com/gpu=all"
        "--ipc=host"
        "--ulimit=memlock=-1"
        "--cap-drop=all"
        "--security-opt=no-new-privileges"
      ];
      cmd = [
        "--served-name"
        modelName
        "--max-ctx"
        "1M"
        # The journal has it
        "--log-file"
        "off"
      ];
    };

    systemd.services."podman-${serviceName}" = {
      requires = [ "${serviceName}-model.service" ];
      after = [ "${serviceName}-model.service" ];
    };

    # Checks the key LiteLLM sends to self-hosted models
    systemd.services."${serviceName}-gateway" = {
      description = "API key check in front of QEngine";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      script = ''
        API_KEY=$(< "$CREDENTIALS_DIRECTORY/api-key")
        export API_KEY
        exec ${lib.getExe pkgs.caddy} run --config ${gatewayConfig} --adapter caddyfile
      '';
      serviceConfig = {
        DynamicUser = true;
        LoadCredential = "api-key:${config.sops.secrets."vllm-api-key".path}";
        Restart = "on-failure";
        ProtectHome = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        LockPersonality = true;
      };
    };
    sops.secrets."vllm-api-key".restartUnits = [ "${serviceName}-gateway.service" ];

    networking.firewall.allowedTCPPorts = [ port ];

    users.users.${serviceName} = {
      isSystemUser = true;
      group = serviceName;
      home = cfg.dataDir;
    };
    users.groups.${serviceName} = { };

    # Ensure data directory exists (for custom paths)
    systemd.tmpfiles.rules = lib.mkIf (cfg.dataDir != defaultDataDir) [
      "d ${cfg.dataDir} 0755 ${serviceName} ${serviceName} -"
    ];

    # Persist default data directory
    codgician.system.impermanence.extraItems = lib.mkIf (cfg.dataDir == defaultDataDir) [
      {
        type = "directory";
        path = cfg.dataDir;
        user = serviceName;
        group = serviceName;
      }
    ];

    codgician.services.prometheus.scrapeConfigs.extraConfigs = [
      {
        job_name = serviceName;
        scrape_interval = "2s";
        static_configs = [
          {
            targets = [ "127.0.0.1:${toString metricsPort}" ];
            labels.instance = config.networking.hostName;
          }
        ];
      }
    ];

    codgician.services.grafana.provision = {
      prometheus.timeInterval = "2s";
      dashboards = [ dashboard ];
    };
  };
}
