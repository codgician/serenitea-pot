{
  config,
  lib,
  pkgs,
  utils,
  ...
}:
let
  cfg = config.codgician.services.meshcentral;
  types = lib.types;
  domain = "amt.${lib.codgician.zone}";
in
{
  options.codgician.services.meshcentral = {
    enable = lib.mkEnableOption "MeshCentral";
    package = lib.mkPackageOption pkgs "meshcentral" { };

    host = lib.mkOption {
      type = types.str;
      default = "127.0.0.1";
      description = ''
        Host for meshcentral to listen on.
      '';
    };

    port = lib.mkOption {
      type = types.port;
      default = 3001;
      description = "TCP port for meshcentral to listen.";
    };
  };

  config = lib.mkMerge [
    # Meshcentral configurations
    (lib.mkIf cfg.enable {
      codgician.services.nginx.reverseProxies.meshcentral.proxyPass =
        "http://${cfg.host}:${toString cfg.port}";

      services.meshcentral = {
        enable = true;
        settings = {
          domains."" = {
            showPasswordLogin = false;
            allowedOrigin = [ domain ];
            authStrategies.oidc = {
              issuer = config.codgician.services.authelia.instances.main.url;
              client =
                let
                  url = "https://${domain}";
                in
                {
                  client_id = "meshcentral";
                  client_secret._secret = config.sops.secrets.meshcentral-oidc-secret-authelia-main.path;
                  redirect_uri = "${url}/auth-oidc-callback";
                  post_logout_redirect_uri = "${url}/login";
                  token_endpoint_auth_method = "client_secret_post";
                };
              groups = {
                recursive = true;
                required = [
                  "meshcentral-admins"
                  "meshcentral-users"
                ];
                siteadmin = [ "meshcentral-admins" ];
                revokeAdmin = true;
                sync.filter = [
                  "meshcentral-users"
                  "meshcentral-admins"
                ];
                claim = "groups";
              };
              newAccounts = true;
            };
          };
          settings = {
            PortBind = cfg.host;
            Port = cfg.port;
            TlsOffload = "127.0.0.1,::1";
          };
        };
      };

      # Make meshcentral config module support secrets
      systemd.services.meshcentral = {
        serviceConfig = {
          ExecStartPre = "+${pkgs.writeShellScript "meshcentral-pre-start" (utils.genJqSecretsReplacementSnippet config.services.meshcentral.settings "/run/meshcentral/config.json")}";
          ExecStart = lib.mkForce "${cfg.package}/bin/meshcentral --datapath /var/lib/meshcentral --configfile /run/meshcentral/config.json";
          RuntimeDirectory = "meshcentral";
          RuntimeDirectoryMode = "0700";
        };
      };

      sops.secrets.meshcentral-oidc-secret-authelia-main.restartUnits = [ "meshcentral.service" ];
    })

    {
      codgician.services.nginx.reverseProxies.meshcentral = {
        domains = [ domain ];
        locations."/".extraConfig = ''
          proxy_buffering off;
        '';
      };
    }
  ];
}
