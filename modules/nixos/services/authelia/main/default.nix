args@{
  config,
  lib,
  pkgs,
  ...
}:
let
  name = "main";
  serviceName = "authelia-${name}";
  cfg = config.codgician.services.authelia.instances.${name};
  types = lib.types;
  inherit (lib.codgician) zone;
  inherit (config.codgician.services.postfix) sender;
  inherit (config.codgician.services) nginx;
in
{
  options.codgician.services.authelia.instances.${name} = {
    enable = lib.mkEnableOption "the Authelia portal";
    package = lib.mkPackageOption pkgs "authelia" { };

    sessionDomain = lib.mkOption {
      type = types.str;
      default = zone;
      defaultText = lib.literalExpression "lib.codgician.zone";
      example = "example.com";
      description = "The session domain for Authelia instance ${name}.";
    };

    domain = lib.mkOption {
      type = types.str;
      default = "auth.${cfg.sessionDomain}";
      defaultText = lib.literalExpression ''"auth.''${config.codgician.services.authelia.instances.${name}.sessionDomain}"'';
      example = "auth.example.com";
      description = "The authentication domain for Authelia instance ${name}.";
    };

    user = lib.mkOption {
      type = types.str;
      default = serviceName;
      description = "User under which Authelia instance ${name} runs.";
    };

    group = lib.mkOption {
      type = types.str;
      default = serviceName;
      description = "Group under which Authelia instance ${name} runs.";
    };

    database = lib.mkOption {
      type = types.enum [
        "sqlite"
        "postgresql"
      ];
      default = "sqlite";
      example = "postgresql";
      description = "Database backend for Authelia instance ${name}.";
    };

    url = lib.mkOption {
      type = types.str;
      default = "https://${builtins.head nginx.reverseProxies.${serviceName}.domains}";
      readOnly = true;
      description = "URL of the portal, which is where its site is.";
    };
  };

  config = lib.mkMerge [
    { codgician.services.nginx.reverseProxies.${serviceName}.domains = [ cfg.domain ]; }

    (lib.mkIf cfg.enable {
      codgician.services.nginx.reverseProxies.${serviceName}.proxyPass =
        "http://unix:/run/${serviceName}/${name}.sock";

      services.authelia.instances.${name} = {
        enable = true;
        inherit (cfg)
          package
          user
          group
          ;

        secrets = {
          jwtSecretFile = config.sops.secrets."authelia-main-jwt".path;
          sessionSecretFile = config.sops.secrets."authelia-main-session".path;
          storageEncryptionKeyFile = config.sops.secrets."authelia-main-storage".path;
        };

        settingsFiles = [
          config.sops.secrets."authelia-main-jwks".path
        ];

        settings = {
          theme = "auto";
          # nixpkgs defaults to debug, which logs every authorized URL with its query.
          log.level = "info";
          server.address = "unix:///run/${serviceName}/${name}.sock?umask=0117";
          default_2fa_method = "webauthn";

          # Identity providers
          identity_providers.oidc = import ./oidc.nix args;

          # Use file backend for simplicity
          authentication_backend.file = {
            path = "/var/lib/authelia-main/users.yml";
            search.email = true;
            password = {
              algorithm = "argon2";
              argon2 = {
                variant = "argon2id";
                iterations = 3;
                memory = 65536;
                parallelism = 4;
                key_length = 32;
                salt_length = 16;
              };
            };
          };

          session = {
            name = "authelia_session_${name}";
            same_site = "lax";
            expiration = "1h";
            inactivity = "5m";
            remember_me = "1M";
            cookies = [
              {
                domain = cfg.sessionDomain;
                authelia_url = cfg.url;
              }
            ];
            redis = {
              host = config.services.redis.servers.${serviceName}.unixSocket;
            };
          };

          storage = {
            postgres = lib.mkIf (cfg.database == "postgresql") {
              address = "unix:///run/postgresql";
              database = "authelia-${name}";
              username = "authelia-${name}";
            };
          };

          access_control = {
            default_policy = "two_factor";
            # A rule for every site this host knows that names who may pass:
            # the sites of the service modules and of this host's own files.
            rules =
              lib.concatLists (
                lib.mapAttrsToList (
                  _: site:
                  lib.optionals (site.authelia != null) (
                    if site.authelia.anyone then
                      # The catch-all below already asks anyone for two factors.
                      lib.optional (site.authelia.policy != "two_factor") {
                        domain = site.domains;
                        inherit (site.authelia) policy;
                      }
                    else
                      lib.optionals (site.authelia.users ++ site.authelia.groups != [ ]) [
                        {
                          domain = site.domains;
                          inherit (site.authelia) policy;
                          subject =
                            map (user: "user:${user}") site.authelia.users
                            ++ map (group: "group:${group}") site.authelia.groups;
                        }
                        {
                          domain = site.domains;
                          policy = "deny";
                        }
                      ]
                  )
                ) nginx.reverseProxies
              )
              ++ [
                # Explicit catch-all matching default_policy: functionally
                # identical to relying on default_policy, but silences
                # Authelia's "no rules specified" startup warning.
                {
                  domain_regex = "^.*$";
                  policy = "two_factor";
                }
              ];
          };

          notifier = {
            smtp = {
              address = "smtp://localhost:25";
              inherit sender;
              subject = "[Authelia] {title}";
              identifier = cfg.sessionDomain;
              timeout = "15s";
              startup_check_address = sender;
              # Local smtp relay (postfix on localhost:25) doesn't offer
              # STARTTLS; disable_require_tls alone (opportunistic TLS) is
              # sufficient and avoids the disable_starttls insecure-plaintext
              # warning.
              disable_require_tls = true;
            };
          };

          totp = {
            issuer = zone;
            algorithm = "SHA1";
            digits = 6;
            period = 30;
            skew = 1;
            secret_size = 32;
            allowed_algorithms = [
              "SHA1"
              "SHA256"
              "SHA512"
            ];
            allowed_digits = [
              6
              8
            ];
            allowed_periods = [ 30 ];
            disable_reuse_security_policy = false;
          };

          webauthn = {
            enable_passkey_login = true;
            attestation_conveyance_preference = "direct";
            experimental_enable_passkey_uv_two_factors = true;
            experimental_enable_passkey_upgrade = true;
            display_name = "Authelia";
            timeout = "60s";
            selection_criteria = {
              attachment = "";
              discoverability = "required";
              user_verification = "required";
            };
            # @compass authelia-without-fido-metadata
            metadata = {
              enabled = false;
              validate_entry = false;
            };
          };
        };
      };

      # Add to authorized users of postfix
      codgician.services.postfix.authorizedUsers = [ "root" ];

      # Grant access to /run
      systemd.services.${serviceName}.serviceConfig = {
        RuntimeDirectory = serviceName;
        RuntimeDirectoryMode = "0755";

        # Exponential restart backoff: avoids hammering upstream dependencies
        # (e.g. the WebAuthn MDS3 metadata service) with a request every
        # RestartSec while crash-looping.
        RestartSteps = 5;
        RestartMaxDelaySec = "5min";
      };

      # Add nginx to authelia group for socket access
      users.groups.${cfg.group}.members = lib.mkIf nginx.enable [ "nginx" ];

      # Redis
      services.redis.servers.${serviceName} = {
        enable = true;
        inherit (cfg) user group;
        unixSocketPerm = 660;
      };

      # sops secrets
      sops.secrets =
        lib.genAttrs
          [
            "authelia-main-jwt"
            "authelia-main-session"
            "authelia-main-storage"
            "authelia-main-jwks"
          ]
          (_: {
            owner = cfg.user;
            inherit (cfg) group;
            mode = "0600";
            restartUnits = [ "${serviceName}.service" ];
          });

      # Persist default data directory
      codgician.system.impermanence.extraItems = [
        {
          type = "directory";
          path = "/var/lib/${serviceName}";
          inherit (cfg) user group;
        }
      ];
    })

    # PostgreSQL
    (lib.mkIf (cfg.enable && cfg.database == "postgresql") {
      codgician.services.postgresql.enable = true;
      services.postgresql = {
        ensureDatabases = [ "authelia-${name}" ];
        ensureUsers = [
          {
            name = "authelia-${name}";
            ensureDBOwnership = true;
          }
        ];
      };
    })
  ];
}
