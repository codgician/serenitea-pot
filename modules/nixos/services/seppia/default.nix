{
  config,
  lib,
  pkgs,
  ...
}:
let
  serviceName = "seppia";
  cfg = config.codgician.services.seppia;
  inherit (lib) types;

  defaultDataDir = "/var/lib/seppia";
  port = 8003;
  # Serves /metrics and /admin without a key
  adminPort = 8004;
  driverVersion = config.hardware.nvidia.package.version;

  dashboard = builtins.toFile "seppia-dashboard.json" (builtins.toJSON (import ./dashboard.nix));
in
{
  options.codgician.services.seppia = {
    enable = lib.mkEnableOption "Seppia inference server";

    package = lib.mkPackageOption pkgs [ "nur" "repos" "codgician" "seppia-bin" ] { };

    model = lib.mkOption {
      type = types.str;
      description = "Hugging Face repository of the model. The part after the slash is its name in the API.";
      example = "meta-models/Muse-Glimmer-1.5-30B-NVFP4";
    };

    drafter = lib.mkOption {
      type = types.str;
      description = "Hugging Face repository of the model's DFlash2 drafter.";
      example = "meta-models/Muse-Glimmer-1.5-30B-NVFP4-assistant";
    };

    contextLength = lib.mkOption {
      type = types.ints.positive;
      description = "Tokens of prompt and output together that one request may use.";
      example = 262144;
    };

    idleSessionMemory = lib.mkOption {
      type = types.ints.unsigned;
      description = "GiB of RAM for sessions that no longer fit on the GPU.";
      example = 32;
    };

    dataDir = lib.mkOption {
      type = types.path;
      default = defaultDataDir;
      description = "Home of the service, with the downloaded models.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.versionAtLeast driverVersion cfg.package.minDriverVersion;
        message = "codgician.services.seppia: the package needs NVIDIA driver ${cfg.package.minDriverVersion} or later, but this host has ${driverVersion}.";
      }
    ];

    systemd.services.${serviceName} = {
      description = "Seppia inference server";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];
      path = [
        cfg.package
        pkgs.python3Packages.huggingface-hub
      ];
      # `hf download` prints the path of the snapshot, the cached one when the
      # Hub is unreachable.
      # - KV format: without one, Seppia falls back to as few as 2 bits when memory is short, and
      #   only its log says so.
      # - Prompt chunks and restore points: faster with about four agents, but only together.
      #   @compass glimmer-engine-speed
      # - No disk cache: with it every session waits whenever one of them finishes a turn.
      script = ''
        model=$(hf download --quiet ${lib.escapeShellArg cfg.model})
        drafter=$(hf download --quiet ${lib.escapeShellArg cfg.drafter})
        exec seppia serve "$model" \
          --model-id ${lib.escapeShellArg (baseNameOf cfg.model)} \
          --drafter hybrid --drafter-path "$drafter" \
          --ctx ${toString cfg.contextLength} \
          --quant kv=fp8 \
          --kv-host-budget ${toString cfg.idleSessionMemory}G \
          --itl-target-ms 300 --checkpoint-slots 16 \
          --host 0.0.0.0 --port ${toString port} \
          --admin-port ${toString adminPort} \
          --api-key-file "$CREDENTIALS_DIRECTORY/api-key" \
          --no-banner
      '';
      serviceConfig = {
        User = serviceName;
        Group = serviceName;
        LoadCredential = "api-key:${config.sops.secrets."vllm-api-key".path}";
        Restart = "on-failure";
        RestartSec = "10s";
        NoNewPrivileges = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        ReadWritePaths = [ cfg.dataDir ];
        PrivateTmp = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        LockPersonality = true;
      };
    };

    users.users.${serviceName} = {
      isSystemUser = true;
      group = serviceName;
      home = cfg.dataDir;
    };
    users.groups.${serviceName} = { };

    # The key LiteLLM sends to self-hosted models
    sops.secrets."vllm-api-key".restartUnits = [ "${serviceName}.service" ];

    networking.firewall.allowedTCPPorts = [ port ];

    # Ensure data directory exists (for custom paths)
    systemd.tmpfiles.rules = lib.mkIf (cfg.dataDir != defaultDataDir) [
      "d ${cfg.dataDir} 0700 ${serviceName} ${serviceName} -"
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
            targets = [ "127.0.0.1:${toString adminPort}" ];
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
