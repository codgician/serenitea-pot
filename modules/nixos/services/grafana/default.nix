{
  config,
  lib,
  pkgs,
  ...
}:
let
  serviceName = "grafana";
  cfg = config.codgician.services.grafana;
  db = config.codgician.services.postgresql.databases.${serviceName}.result;
  types = lib.types;
  authelia = config.codgician.services.authelia.instances.main.url;
  domain = "lumenstone.${lib.codgician.zone}";
  defaultDataDir = "/var/lib/grafana";

  url = "https://${domain}";

  # The uid Grafana gave this data source from its name; saved references use it.
  prometheusUid = "PBFA97CFB590B2093";

  mkAlertRule = name: alert: {
    uid = name;
    title = name;
    inherit (alert) for;
    condition = "problem";
    data = [
      {
        refId = "value";
        relativeTimeRange = {
          from = 600;
          to = 0;
        };
        datasourceUid = prometheusUid;
        model = {
          refId = "value";
          inherit (alert) expr;
          instant = true;
        };
      }
      {
        refId = "problem";
        datasourceUid = "__expr__";
        model = {
          refId = "problem";
          type = "math";
          expression = "is_number($value)";
        };
      }
    ];
    # A query that finds no problem returns nothing.
    noDataState = "OK";
    # Without Prometheus every rule fails; the urgent ones say so.
    execErrState = if alert.urgent then "Error" else "KeepLast";
    annotations.summary = "{{ if $labels.instance }}${alert.summary}{{ else }}Grafana cannot query Prometheus, so nothing is being watched{{ end }}";
    labels.report = if alert.urgent then "now" else "daily";
  };

  mkMailContact = name: disableResolveMessage: {
    orgId = 1;
    inherit name;
    receivers = [
      {
        uid = name;
        type = "email";
        inherit disableResolveMessage;
        settings = {
          addresses = config.codgician.services.postfix.operator;
          singleEmail = true;
        };
      }
    ];
  };

  dashboardsDir = pkgs.runCommand "grafana-dashboards" { } ''
    mkdir -p $out
    ${lib.concatMapStrings (
      dashboard:
      let
        dashboardFile = if builtins.isAttrs dashboard then dashboard.path else dashboard;
      in
      ''
        cp ${dashboardFile} $out/
      ''
    ) cfg.provision.dashboards}
  '';
in
{
  options.codgician.services.grafana = {
    enable = lib.mkEnableOption "Grafana";

    package = lib.mkPackageOption pkgs "grafana" { };

    dataDir = lib.mkOption {
      type = types.path;
      default = defaultDataDir;
      description = "Data directory for Grafana.";
    };

    provision = {
      prometheus = {
        enable = lib.mkEnableOption "Provision Prometheus as a datasource";

        url = lib.mkOption {
          type = types.str;
          default = "http://localhost:${toString config.services.prometheus.port}";
          defaultText = lib.literalExpression ''"http://localhost:''${toString config.services.prometheus.port}"'';
          description = "URL of the Prometheus server.";
        };

        isDefault = lib.mkOption {
          type = types.bool;
          default = true;
          description = "Whether Prometheus should be the default datasource.";
        };

        timeInterval = lib.mkOption {
          type = types.str;
          default = "1m";
          description = "Minimum Prometheus query and scrape interval used by Grafana.";
        };
      };

      alerts = lib.mkOption {
        type = types.attrsOf (
          types.submodule {
            options = {
              expr = lib.mkOption {
                type = types.str;
                example = "up == 0";
                description = "Prometheus query for the problem. Each series it returns is one alert.";
              };

              for = lib.mkOption {
                type = types.str;
                example = "15m";
                description = "How long the problem has to last before it is reported.";
              };

              urgent = lib.mkEnableOption "a mail at once, instead of a place in the report each morning";

              summary = lib.mkOption {
                type = types.str;
                example = "{{ $labels.job }} on {{ $labels.instance }} cannot be scraped";
                description = "What is wrong, as a Grafana template over the labels of the series.";
              };
            };
          }
        );
        default = { };
        description = "Problems found in Prometheus that Grafana mails to the operator.";
      };

      dashboards = lib.mkOption {
        type = types.listOf (
          types.either types.path (
            types.submodule {
              options = {
                path = lib.mkOption {
                  type = types.path;
                  description = "Path to the dashboard JSON file.";
                };
              };
            }
          )
        );
        default = [ ];
        description = "List of dashboard JSON files to provision.";
        example = lib.literalExpression ''
          [
            ./dashboards/nginx.json
            { path = ./dashboards/node.json; }
          ]
        '';
      };
    };
  };

  config = lib.mkMerge [
    { codgician.services.nginx.reverseProxies.grafana.domains = [ domain ]; }

    (lib.mkIf cfg.enable {
      codgician.services.nginx.reverseProxies.grafana.proxyPass = "http://unix:/run/grafana/grafana.sock";

      services.grafana = {
        enable = true;
        inherit (cfg) package dataDir;
        settings = {
          database = {
            inherit (db) host;
            user = db.username;
            name = db.database;
            type = "postgres";
          };

          security = {
            secret_key = "$__file{${config.sops.secrets.grafana-secret-key.path}}";
            strict_transport_security = true;
            admin_password = "$__file{${config.sops.secrets.grafana-admin-password.path}}";
          };

          server = {
            root_url = url;
            protocol = "socket";
            socket = "/run/grafana/grafana.sock";
            socket_mode = "0777";
            enable_gzip = true;
          };

          "auth.generic_oauth" = {
            enabled = true;
            allow_sign_up = true;
            auto_login = true;
            name = "Authelia";
            icon = "signin";
            client_id = "grafana";
            client_secret = "$__file{${config.sops.secrets.grafana-oidc-secret-authelia-main.path}}";
            scopes = [
              "openid"
              "profile"
              "email"
              "groups"
            ];
            empty_scopes = false;
            auth_url = "${authelia}/api/oidc/authorization";
            token_url = "${authelia}/api/oidc/token";
            api_url = "${authelia}/api/oidc/userinfo";
            login_attribute_path = "preferred_username";
            groups_attribute_path = "groups";
            name_attribute_path = "name";
            email_attribute_path = "email";
            use_pkce = true;
            allow_assign_grafana_admin = true;
            # Refrain from adding trailing or, see github:grafana/grafana#106686
            role_attribute_path = builtins.concatStringsSep " || " [
              "contains(groups, 'grafana-admins') && 'GrafanaAdmin'"
              "contains(groups, 'grafana-editors') && 'Editor'"
              "contains(groups, 'grafana-viewers') && 'Viewer'"
            ];
            role_attribute_strict = true;
            skip_org_role_sync = false;
          };

          smtp = {
            enabled = true;
            host = "localhost:25";
            from_name = "Grafana";
            from_address = config.codgician.services.postfix.sender;
          };

          users = {
            verify_email_enabled = true;
            default_theme = "system";
            default_language = "en-US";
            allow_sign_up = false;
            allow_org_create = false;
          };
        };

        # Provisioning configuration
        provision = {
          enable = true;

          datasources.settings.datasources = lib.mkIf cfg.provision.prometheus.enable [
            {
              name = "Prometheus";
              uid = prometheusUid;
              type = "prometheus";
              access = "proxy";
              inherit (cfg.provision.prometheus) url isDefault;
              editable = false;
              jsonData = {
                inherit (cfg.provision.prometheus) timeInterval;
                httpMethod = "POST";
              };
            }
          ];

          dashboards.settings.providers = [
            {
              name = "default";
              options.path = dashboardsDir;
              disableDeletion = true;
              allowUiUpdates = false;
            }
          ];

          # Modules declare their alerts next to their metrics. @compass alerts-from-grafana
          alerting = lib.mkIf (cfg.provision.prometheus.enable && cfg.provision.alerts != { }) {
            rules.settings.groups = [
              {
                orgId = 1;
                name = "alerts";
                folder = "Alerts";
                interval = "1m";
                rules = lib.mapAttrsToList mkAlertRule cfg.provision.alerts;
              }
            ];

            contactPoints.settings.contactPoints = [
              (mkMailContact "operator-now" false)
              (mkMailContact "operator-daily" true)
            ];

            muteTimings.settings.muteTimes = [
              {
                orgId = 1;
                name = "morning";
                time_intervals = [
                  {
                    times = [
                      {
                        start_time = "08:00";
                        end_time = "08:30";
                      }
                    ];
                    location = config.time.timeZone;
                  }
                ];
              }
            ];

            policies.settings.policies = [
              {
                orgId = 1;
                receiver = "operator-now";
                group_by = [ "alertname" ];
                group_wait = "1m";
                group_interval = "5m";
                repeat_interval = "1d";
                routes = [
                  {
                    receiver = "operator-daily";
                    object_matchers = [
                      [
                        "report"
                        "="
                        "daily"
                      ]
                    ];
                    group_by = [ "grafana_folder" ];
                    active_time_intervals = [ "morning" ];
                    # Longer than the morning window, shorter than a day: one mail a day.
                    repeat_interval = "20h";
                  }
                ];
              }
            ];
          };
        };
      };

      # Add to authorized users of postfix
      codgician.services.postfix.authorizedUsers = [ serviceName ];

      codgician.services.postgresql.databases.${serviceName}.request.units = [ serviceName ];

      # Persist data when dataDir is default value
      codgician.system.impermanence.extraItems = lib.mkIf (cfg.dataDir == defaultDataDir) [
        {
          type = "directory";
          path = cfg.dataDir;
          user = serviceName;
          group = serviceName;
        }
      ];

      # sops secrets
      sops.secrets =
        lib.genAttrs
          [
            "grafana-admin-password"
            "grafana-secret-key"
            "grafana-oidc-secret-authelia-main"
          ]
          (_: {
            owner = serviceName;
            restartUnits = [ "grafana.service" ];
          });
    })
  ];
}
