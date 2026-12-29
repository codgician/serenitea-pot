# Sites served next to their backend and through an entry host by the real
# nginx module: the vhosts it generates, the checks it makes and the access
# rules Authelia derives from the sites. Nginx itself is not run.
{ lib, pkgs, ... }:
let
  inherit (pkgs.stdenv.hostPlatform) system;
  staticFiles = pkgs.writeTextDir "static/hello.txt" "static-content\n";

  # Ends in a zone the acme module knows.
  zone = "fixture.${lib.codgician.zone}";
  domain = name: "${name}.${zone}";

  # The shape of a service module: the site outside `enable`, with a location
  # every hop gets; the upstream inside.
  serviceModule =
    name:
    {
      port,
      authelia ? null,
    }:
    { config, lib, ... }:
    {
      options.codgician.services.${name}.enable = lib.mkEnableOption name;

      config = lib.mkMerge [
        {
          codgician.services.nginx.reverseProxies.${name} = {
            domains = [ (domain name) ];
            inherit authelia;
            locations."/shared/".extraConfig = ''
              add_header X-Shared ${name} always;
            '';
          };
        }

        (lib.mkIf config.codgician.services.${name}.enable {
          codgician.services.nginx.reverseProxies.${name}.proxyPass = "http://127.0.0.1:${toString port}";
        })
      ];
    };

  node = lib.codgician.mkNixosSystem {
    hostName = "reverse-proxy";
    inherit system;
    modules = [
      (serviceModule "routing" { port = 8081; })
      (serviceModule "members" {
        port = 8082;
        authelia.users = [ "alice" ];
      })
      # Served by another host; this one is its public entry.
      (serviceModule "remote" {
        port = 8082;
        authelia.groups = [ "staff" ];
      })
      {
        boot.loader.grub.device = "nodev";
        fileSystems."/" = {
          device = "/dev/vda";
          fsType = "ext4";
        };
        system.stateVersion = "26.11";
        codgician.secrets.enable = false;
        security.acme.defaults.email = "reverse-proxy@example.invalid";

        codgician.services = {
          routing.enable = true;
          members.enable = true;

          nginx = {
            enable = true;
            openFirewall = true;

            reverseProxies = {
              # This host is the public entry of a site another host serves.
              remote.proxyPass = "http://127.0.0.1:8082";

              # What a host adds to a site.
              routing.locations = {
                "/".extraConfig = ''
                  add_header X-Location-Extra preserved always;
                '';
                "/inherited/" = { };
                "/custom/".proxyPass = "http://127.0.0.1:8082/mapped/";
                "/static/" = {
                  root = staticFiles;
                  tryFiles = "$uri =404";
                };
              };

              # A site without a module.
              appliance = {
                domains = [ (domain "appliance") ];
                authelia.anyone = true;
                secretPaths = [ "/api/webhook/" ];
                proxyPass = "http://127.0.0.1:8082";
              };

              # The portal's site, here at a fixture domain.
              authelia-main = {
                domains = lib.mkForce [ (domain "auth") ];
                proxyPass = lib.mkForce "http://127.0.0.1:8083";
              };
            };
          };
        };
      }
    ];
  };

  nodeWith = module: (node.extendModules { modules = [ module ]; }).config;
  inherit (node.config.services.nginx) virtualHosts;
  sites = removeAttrs virtualHosts [
    "_"
    "localhost"
  ];

  # What the nginx module rejects, by the first line of its message.
  rejected =
    module:
    lib.sort lib.lessThan (
      map (failed: lib.head (lib.splitString "\n" failed.message)) (
        lib.filter (check: !check.assertion && lib.hasPrefix "nginx:" check.message)
          (nodeWith module).assertions
      )
    );

  hasLine = line: location: lib.hasInfix line (location.extraConfig or "");

  # Where nginx asks the portal, given this host's upstream for its site.
  asksPortal =
    proxyPass:
    let
      nginx =
        (nodeWith {
          codgician.services.nginx.reverseProxies.authelia-main.proxyPass = lib.mkOverride 40 proxyPass;
        }).services.nginx;
      location = nginx.virtualHosts.members.locations."/internal/authelia/authz";
    in
    {
      inherit (location) proxyPass;
      host = hasLine "proxy_set_header Host ${domain "auth"};" location;
      upstreams = lib.mapAttrs (
        _: upstream: lib.mapAttrs (_: s: s.resolve) upstream.servers
      ) nginx.upstreams;
    };

  expectations = {
    "vhosts of the node" = {
      actual = lib.mapAttrs (_: vhost: {
        inherit (vhost) serverName forceSSL;
        root = vhost.locations."/".proxyPass;
        asksAuthelia = vhost.locations ? "/internal/authelia/authz";
        shared = vhost.locations ? "/shared/";
      }) sites;
      expected =
        let
          vhost = name: root: asksAuthelia: shared: {
            serverName = domain name;
            forceSSL = true;
            inherit root asksAuthelia shared;
          };
        in
        {
          appliance = vhost "appliance" "http://127.0.0.1:8082" true false;
          authelia-main = vhost "auth" "http://127.0.0.1:8083" false false;
          members = vhost "members" "http://127.0.0.1:8082" true true;
          remote = vhost "remote" "http://127.0.0.1:8082" true true;
          routing = vhost "routing" "http://127.0.0.1:8081" false true;
        };
    };

    # Locations go to the site's upstream unless they say otherwise; the
    # settings of "/" keep the upstream.
    "locations of routing" = {
      actual = lib.mapAttrs (_: location: {
        inherit (location) proxyPass root;
      }) (removeAttrs virtualHosts.routing.locations [ "/robots.txt" ]);
      expected = {
        "/" = {
          proxyPass = "http://127.0.0.1:8081";
          root = null;
        };
        "/inherited/" = {
          proxyPass = "http://127.0.0.1:8081";
          root = null;
        };
        "/custom/" = {
          proxyPass = "http://127.0.0.1:8082/mapped/";
          root = null;
        };
        "/static/" = {
          proxyPass = null;
          root = staticFiles;
        };
        "/shared/" = {
          proxyPass = "http://127.0.0.1:8081";
          root = null;
        };
      };
    };

    "settings of a location" = {
      actual = {
        rootExtra = hasLine "X-Location-Extra preserved" virtualHosts.routing.locations."/";
        sharedHere = hasLine "X-Shared routing" virtualHosts.routing.locations."/shared/";
        sharedAtEntry = hasLine "X-Shared remote" virtualHosts.remote.locations."/shared/";
        sharedAtEntryUpstream = virtualHosts.remote.locations."/shared/".proxyPass;
      };
      expected = {
        rootExtra = true;
        sharedHere = true;
        sharedAtEntry = true;
        sharedAtEntryUpstream = "http://127.0.0.1:8082";
      };
    };

    # Every host that proxies a site with a policy asks the portal before
    # every location of the site.
    "locations that do not ask Authelia" = {
      actual = lib.genAttrs [ "appliance" "members" "remote" ] (
        name:
        lib.attrNames (
          lib.filterAttrs (
            _: location: !hasLine "auth_request /internal/authelia/authz;" location
          ) virtualHosts.${name}.locations
        )
      );
      expected = lib.genAttrs [ "appliance" "members" "remote" ] (_: [
        "/internal/authelia/authz"
        "/robots.txt"
      ]);
    };

    # A name nginx reads at startup keeps it from starting without DNS.
    # @compass nginx-resolves-names-at-start
    "where nginx asks the portal" = {
      actual = {
        socket = asksPortal "http://unix:/run/portal.sock";
        entry = asksPortal "https://192.0.2.1";
        byName = asksPortal null;
      };
      expected = {
        socket = {
          proxyPass = "http://unix:/run/portal.sock:/api/authz/auth-request";
          host = true;
          upstreams = { };
        };
        entry = {
          proxyPass = "https://192.0.2.1/api/authz/auth-request";
          host = true;
          upstreams = { };
        };
        byName = {
          proxyPass = "https://${domain "auth"}/api/authz/auth-request";
          host = true;
          upstreams.${domain "auth"}."${domain "auth"}:443" = true;
        };
      };
    };

    "Authelia portal" = {
      actual = node.config.codgician.services.authelia.instances.main.url;
      expected = "https://${domain "auth"}";
    };

    # A rule for every site with subjects, served here or not; `anyone` is
    # left to Authelia's default policy. Sites of the fleet's own modules
    # are left out of the comparison.
    "Authelia rules" = {
      actual =
        lib.filter (rule: lib.any (lib.hasSuffix ".${zone}") (rule.domain or [ ]))
          (nodeWith { codgician.services.authelia.instances.main.enable = true; })
          .services.authelia.instances.main.settings.access_control.rules;
      expected = [
        {
          domain = [ (domain "members") ];
          policy = "two_factor";
          subject = [ "user:alice" ];
        }
        {
          domain = [ (domain "members") ];
          policy = "deny";
        }
        {
          domain = [ (domain "remote") ];
          policy = "two_factor";
          subject = [ "group:staff" ];
        }
        {
          domain = [ (domain "remote") ];
          policy = "deny";
        }
      ];
    };

    "error log threshold of sites" = {
      actual = lib.mapAttrs (_: vhost: lib.hasInfix "error_log stderr crit;" vhost.extraConfig) sites;
      expected = {
        appliance = true;
        authelia-main = false;
        members = false;
        remote = false;
        routing = false;
      };
    };

    "what nginx rejects" = {
      actual = rejected {
        codgician.services.nginx = {
          # A misspelt name: no site declares a domain for it.
          reverseProxies.remot.proxyPass = "http://127.0.0.1:8082";

          # A "/" that says it goes nowhere.
          reverseProxies.remote.locations."/".proxyPass = null;

          # Invalid secretPaths entries.
          reverseProxies.badpath.secretPaths = [ "api/webhook/" ];
          reverseProxies.badquery.secretPaths = [ "/api?token=" ];

          # Neither subjects nor `anyone`, and both.
          reverseProxies.open.authelia = { };
          reverseProxies.both.authelia = {
            users = [ "alice" ];
            anyone = true;
          };
        };
      };
      expected = [
        ''nginx: "remot" has no domain. The module that owns the site, or `sites.nix` in the nginx module for a site without one, sets `reverseProxies.remot.domains`; check the spelling of the name.''
        ''nginx: "remote" has nothing to serve at "/". Set `proxyPass`, or make the "/" location serve something.''
        ''nginx: reverseProxies.badpath.secretPaths entries must start with "/" and contain no query string.''
        ''nginx: reverseProxies.badquery.secretPaths entries must start with "/" and contain no query string.''
        "nginx: reverseProxies.both.authelia needs `users` or `groups`, or `anyone = true`, and not both."
        "nginx: reverseProxies.open.authelia needs `users` or `groups`, or `anyone = true`, and not both."
      ];
    };
  };

  failures = lib.filterAttrs (_: e: e.actual != e.expected) expectations;

  # Run the real nginx binary on a config generated by `codgician.services.nginx`
  # and verify query strings and `secretPaths` never reach access or error logs.
  logNode = nodeWith {
    services.nginx = {
      defaultListenAddresses = [ "127.0.0.1" ];
      defaultHTTPListenPort = 18080;
      defaultSSLListenPort = 18443;
      virtualHosts._.rejectSSL = lib.mkForce false;
    };

    codgician.services = {
      routing.enable = lib.mkForce false;
      members.enable = lib.mkForce false;

      nginx.reverseProxies = {
        remote.proxyPass = lib.mkForce null;
        appliance.proxyPass = lib.mkForce null;
        authelia-main.proxyPass = lib.mkOverride 40 null;

        ordinary = {
          domains = [ (domain "ordinary") ];
          https = false;
          proxyPass = "http://127.0.0.1:18081";
          locations."/dead".proxyPass = "http://127.0.0.1:1";
        };

        query-secret = {
          domains = [ (domain "bubbles") ];
          https = false;
          secretQuery = true;
          proxyPass = "http://127.0.0.1:18081";
          locations."/dead".proxyPass = "http://127.0.0.1:1";
        };

        path-secret = {
          domains = [ (domain "hass") ];
          https = false;
          secretPaths = [
            "/api/webhook/"
            "/api/hassio_ingress/"
          ];
          proxyPass = "http://127.0.0.1:18081";
          locations."/api/webhook/dead-".proxyPass = "http://127.0.0.1:1";
        };
      };
    };
  };

in
{
  checks = {
    reverseProxyRouting =
      assert lib.assertMsg (failures == { }) "reverse-proxy: ${builtins.toJSON failures}";
      pkgs.runCommand "reverse-proxy-routing" { } "touch $out";

    reverseProxyLogRedaction =
      pkgs.runCommand "reverse-proxy-log-redaction"
        {
          nativeBuildInputs = [
            logNode.services.nginx.package
            pkgs.curl
            pkgs.gnugrep
            pkgs.gnused
            pkgs.prometheus-nginxlog-exporter
            pkgs.python3
          ];
        }
        ''
          set -euo pipefail
          mkdir -p "$TMPDIR/tmp" "$TMPDIR/web"
          printf 'ok\n' > "$TMPDIR/web/index.html"

          conf=$(printf '%s\n' ${lib.escapeShellArg logNode.systemd.services.nginx.serviceConfig.ExecStart} | sed -n "s/.*-c '\([^']*\)'.*/\1/p")
          sed \
            -e "s|/run/nginx/nginx.pid|$TMPDIR/nginx.pid|g" \
            -e "s|/var/log/nginx/access.log|$TMPDIR/access.log|g" \
            -e "s|http {|http {\n  client_body_temp_path $TMPDIR/tmp/body;\n  proxy_temp_path $TMPDIR/tmp/proxy;\n  fastcgi_temp_path $TMPDIR/tmp/fcgi;\n  uwsgi_temp_path $TMPDIR/tmp/uwsgi;\n  scgi_temp_path $TMPDIR/tmp/scgi;|" \
            "$conf" > "$TMPDIR/nginx.conf"

          python3 -m http.server 18081 --bind 127.0.0.1 --directory "$TMPDIR/web" >/dev/null 2>&1 &
          backend_pid=$!
          nginx -p "$TMPDIR" -e "$TMPDIR/error.log" -c "$TMPDIR/nginx.conf" 2>"$TMPDIR/stderr.log" &
          nginx_pid=$!
          trap 'kill "$nginx_pid" "$backend_pid" ''${exporter_pid:-} 2>/dev/null || true' EXIT

          for _ in $(seq 1 50); do
            if curl -fsS -H "Host: ${domain "ordinary"}" http://127.0.0.1:18080/index.html >/dev/null 2>&1; then
              break
            fi
            sleep 0.1
          done

          cat > "$TMPDIR/exporter.yml" <<EOF
          listen:
            address: 127.0.0.1
            port: 18082
          namespaces:
            - name: nginxlog
              format: "\$remote_addr - \$remote_user [\$time_local] \"\$request\" \$status \$body_bytes_sent \"\$http_referer\" \"\$http_user_agent\" \$request_time \$upstream_response_time \$request_length \$server_name"
              source:
                files:
                  - $TMPDIR/access.log
              relabel_configs:
                - target_label: host
                  from: server_name
          EOF
          prometheus-nginxlog-exporter -config-file "$TMPDIR/exporter.yml" >/dev/null 2>&1 &
          exporter_pid=$!
          for _ in $(seq 1 50); do
            if curl -fsS http://127.0.0.1:18082/metrics >/dev/null 2>&1; then
              break
            fi
            sleep 0.1
          done

          # Query and Referer query secrets on an ordinary site.
          curl -sS -o /dev/null \
            -H "Host: ${domain "ordinary"}" \
            -H "Referer: https://elsewhere.example/callback?token=CANARY_REF_QUERY" \
            "http://127.0.0.1:18080/index.html?ApiKey=CANARY_ORDINARY_QUERY"

          # Query secrets on a secretQuery site, with live and offline upstreams.
          curl -sS -o /dev/null \
            -H "Host: ${domain "bubbles"}" \
            "http://127.0.0.1:18080/index.html?limit=25&guid=CANARY_BUBBLES_OK"
          code=$(curl -sS -o /dev/null -w '%{http_code}' \
            -H "Host: ${domain "bubbles"}" \
            "http://127.0.0.1:18080/dead?guid=CANARY_BUBBLES_ERR")
          test "$code" = 502

          # Path secrets: direct, percent-encoded traversal, Referer, and offline upstream.
          curl -sS -o /dev/null \
            -H "Host: ${domain "hass"}" \
            "http://127.0.0.1:18080/api/webhook/CANARY_WEBHOOK_DIRECT?extra=CANARY_WEBHOOK_QUERY"
          curl -sS -o /dev/null --path-as-is \
            -H "Host: ${domain "hass"}" \
            "http://127.0.0.1:18080//api/x/..%2f%77ebhook/CANARY_WEBHOOK_ENCODED"
          curl -sS -o /dev/null \
            -H "Host: ${domain "hass"}" \
            -H "Referer: https://${domain "hass"}/api/hassio_ingress/CANARY_INGRESS_REF/app.js?x=CANARY_INGRESS_Q" \
            "http://127.0.0.1:18080/index.html"
          code=$(curl -sS -o /dev/null -w '%{http_code}' \
            -H "Host: ${domain "hass"}" \
            "http://127.0.0.1:18080/api/webhook/dead-CANARY_WEBHOOK_ERR")
          test "$code" = 502

          # Control: an ordinary site's offline upstream still logs to stderr.
          code=$(curl -sS -o /dev/null -w '%{http_code}' \
            -H "Host: ${domain "ordinary"}" \
            "http://127.0.0.1:18080/dead?diag=CONTROL_ORDINARY_ERR")
          test "$code" = 502

          sleep 0.5
          cat "$TMPDIR/error.log" >> "$TMPDIR/stderr.log" 2>/dev/null || true

          if grep -E 'CANARY_' "$TMPDIR/access.log" "$TMPDIR/stderr.log"; then
            echo "canary leaked into nginx logs" >&2
            exit 1
          fi

          grep -F '"GET /index.html HTTP/1.1" 200' "$TMPDIR/access.log" >/dev/null
          grep -F '"https://elsewhere.example/callback"' "$TMPDIR/access.log" >/dev/null
          grep -F '"GET /dead HTTP/1.1" 502' "$TMPDIR/access.log" >/dev/null
          test "$(grep -Fc '"GET /api/webhook/*** HTTP/1.1"' "$TMPDIR/access.log")" -ge 3
          grep -F '"https://${domain "hass"}/api/hassio_ingress/***"' "$TMPDIR/access.log" >/dev/null
          grep -F 'CONTROL_ORDINARY_ERR' "$TMPDIR/stderr.log" >/dev/null

          metrics=$(curl -fsS http://127.0.0.1:18082/metrics)
          printf '%s\n' "$metrics" | grep -F 'nginxlog_parse_errors_total 0' >/dev/null
          printf '%s\n' "$metrics" | grep -F 'nginxlog_http_response_count_total{host="${domain "bubbles"}",method="GET",status="502"} 1' >/dev/null

          touch "$out"
        '';
  };
}
