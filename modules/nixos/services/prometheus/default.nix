{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.codgician.services.prometheus;
  defaultDataDir = "/var/lib/prometheus2";
  inherit (config.services.prometheus) exporters;

  textfileDir = "prometheus-node-exporter";

  # Explicit 127.0.0.1 matches the listen addresses (avoids IPv6 resolution issues)
  mkLocalScrape = job_name: port: {
    inherit job_name;
    static_configs = [
      {
        targets = [ "127.0.0.1:${toString port}" ];
        labels = {
          instance = config.networking.hostName;
        };
      }
    ];
  };
in
{
  options.codgician.services.prometheus = {
    enable = lib.mkEnableOption "prometheus";
    package = lib.mkPackageOption pkgs "prometheus" { };

    dataDir = lib.mkOption {
      type = lib.types.path;
      default = defaultDataDir;
      description = "Path where Prometheus stores its metrics data.";
    };

    scrapeConfigs = {
      prometheus = lib.mkEnableOption "Prometheus self-scrape";

      nginx = lib.mkEnableOption "Nginx exporter scrape (stub_status)";

      nginxlog = lib.mkEnableOption "Nginxlog exporter scrape (access logs)";

      host = lib.mkEnableOption "Scrape of this machine's services, file systems and ZFS pools";

      extraConfigs = lib.mkOption {
        type = lib.types.listOf lib.types.attrs;
        default = [ ];
        description = "Scrape configurations added after those of Prometheus itself and of nginx.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    services.prometheus = {
      enable = true;
      inherit (cfg) package;
      listenAddress = "127.0.0.1"; # Security: bind to localhost only

      exporters = lib.mkIf cfg.scrapeConfigs.host {
        node = {
          enable = true;
          listenAddress = "127.0.0.1";
          enabledCollectors = [
            "systemd"
            "systemd.enable-restarts-metrics"
          ];
          extraFlags = [ "--collector.textfile.directory=/etc/${textfileDir}" ];
        };
        zfs = lib.mkIf config.boot.zfs.enabled {
          enable = true;
          listenAddress = "127.0.0.1";
        };
      };
      scrapeConfigs =
        lib.optional cfg.scrapeConfigs.prometheus (
          mkLocalScrape "prometheus" config.services.prometheus.port
        )
        ++ lib.optional cfg.scrapeConfigs.nginx (
          mkLocalScrape "nginx" config.services.prometheus.exporters.nginx.port
        )
        ++ lib.optional cfg.scrapeConfigs.nginxlog (
          mkLocalScrape "nginxlog" config.services.prometheus.exporters.nginxlog.port
        )
        ++ lib.optionals cfg.scrapeConfigs.host (
          [ (mkLocalScrape "node" exporters.node.port) ]
          ++ lib.optional exporters.zfs.enable (mkLocalScrape "zfs" exporters.zfs.port)
        )
        ++ cfg.scrapeConfigs.extraConfigs;
    };

    # The services that this host is meant to keep running. @compass alerts-from-grafana
    environment.etc."${textfileDir}/services.prom" = lib.mkIf cfg.scrapeConfigs.host {
      source = pkgs.runCommand "services.prom" { nativeBuildInputs = [ pkgs.python3 ]; } ''
        python3 ${./expected-services.py} ${config.environment.etc."systemd/system".source} > $out
      '';
    };

    codgician.services.grafana.provision.alerts = lib.mkMerge [
      {
        target-down = {
          expr = "up == 0";
          for = "15m";
          summary = "Prometheus gets no metrics from {{ $labels.job }} on {{ $labels.instance }}";
        };
      }

      (lib.mkIf cfg.scrapeConfigs.host {
        service-not-running = {
          expr = ''
            nixos_service_expected unless on (instance, name)
              avg_over_time(node_systemd_unit_state{state="active"}[10m]) >= 0.5
          '';
          for = "10m";
          urgent = true;
          summary = "{{ $labels.name }} should be running on {{ $labels.instance }}, but is not";
        };

        unit-failed = {
          expr = ''node_systemd_unit_state{state="failed"} == 1'';
          for = "15m";
          summary = "{{ $labels.name }} failed on {{ $labels.instance }}";
        };

        service-restarting = {
          expr = "increase(node_systemd_service_restart_total[1d]) >= 10";
          for = "15m";
          summary = "{{ $labels.name }} on {{ $labels.instance }} restarted {{ printf \"%.0f\" $values.value.Value }} times in a day";
        };

        file-system-full = {
          expr = ''1 - node_filesystem_avail_bytes{fstype=~"btrfs|ext4|vfat|xfs"} / node_filesystem_size_bytes > 0.85'';
          for = "1h";
          summary = "{{ $labels.mountpoint }} on {{ $labels.instance }} is {{ humanizePercentage $values.value.Value }} full";
        };

        pool-full = lib.mkIf exporters.zfs.enable {
          expr = "zfs_pool_allocated_bytes / zfs_pool_size_bytes > 0.85";
          for = "1h";
          summary = "ZFS pool {{ $labels.pool }} on {{ $labels.instance }} is {{ humanizePercentage $values.value.Value }} full";
        };
      })
    ];

    # BindPaths for custom data directory
    systemd.services.prometheus.serviceConfig.BindPaths = lib.mkIf (cfg.dataDir != defaultDataDir) [
      "${cfg.dataDir}:${defaultDataDir}"
    ];

    # Persist data directory (only when using default location)
    codgician.system.impermanence.extraItems = lib.mkIf (cfg.dataDir == defaultDataDir) [
      {
        type = "directory";
        path = cfg.dataDir;
      }
    ];
  };
}
