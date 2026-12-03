{ config, lib, ... }:
let
  inherit (lib.codgician) zone;

  # Where the hosts behind lumine are reached
  paimon = "https://192.168.0.22";
  nahida = "https://192.168.0.23";
in
{
  codgician = {
    services.anubis = {
      enable = true;
      cookieDomain = zone;
    };

    services.matrix-tuwunel.elementWeb = true;

    services.nginx = {
      enable = true;
      openFirewall = true;

      landingPage = {
        domain = zone;
        footer = "Our paths will surely cross";
      };

      # Sites lumine is the public entry of
      reverseProxies = {
        authelia-main = {
          proxyPass = paimon;
          anubis.enable = true;
        };

        bubbles.proxyPass = "http://192.168.0.24:1234";

        # Off while paimon does not run comfyui
        comfyui.proxyPass = lib.mkIf false paimon;

        dsh-web = {
          proxyPass = nahida;
          locations."/".extraConfig = ''
            access_log off;
            proxy_buffering off;
          '';
        };

        gitlab = {
          proxyPass = paimon;
          anubis.enable = true;
        };
        gns3-server.proxyPass = paimon;
        grafana = {
          proxyPass = paimon;
          anubis.enable = true;
        };

        hass.proxyPass = "http://192.168.0.11:8123";

        jellyfin.proxyPass = paimon;
        jupyter.proxyPass = nahida;
        matrix-tuwunel.proxyPass = paimon;
        open-webui.proxyPass = paimon;
        openvscode-server.proxyPass = nahida;

        saw = {
          proxyPass = "https://192.168.0.28";
          locations."/".extraConfig = lib.mkAfter ''
            client_max_body_size 128M;
            proxy_buffering off;
            include ${config.sops.secrets."saw-basic-auth".path};
          '';
        };

        # Proxmox VE on paimon's management bridge
        simulanka.proxyPass = "https://192.168.0.21";
      };
    };
  };

  sops.secrets."saw-basic-auth" = {
    owner = "nginx";
    reloadUnits = [ "nginx.service" ];
  };
}
