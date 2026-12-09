{ inputs, system, ... }:

final: _prev: {
  llm-agents =
    let
      packages = inputs.llm-agents.packages.${system} or { };
      codexNeedsOpenSSL =
        packages ? codex
        && final.lib.any (
          dep:
          (dep.pname or null) == "aws-lc" && !(final.lib.elem "openssl" (dep.meta.pkgConfigModules or [ ]))
        ) packages.codex.buildInputs
        && !(final.lib.any (dep: (dep.pname or null) == "openssl") packages.codex.buildInputs);
      ovisOmitsCmdScripts =
        packages ? ovis && !(final.lib.hasInfix "cmd-chat.ts" (packages.ovis.unwrapped.installPhase or ""));
    in
    packages
    // final.lib.optionalAttrs (packages ? herdr-app && final.stdenv.hostPlatform.isLinux) {
      # zstd-sys links the system libzstd, which upstream omits from buildInputs on Linux.
      herdr-app = packages.herdr-app.overrideAttrs (old: {
        buildInputs = old.buildInputs ++ [ final.zstd ];
      });
    }
    // final.lib.optionalAttrs ovisOmitsCmdScripts {
      # Ovis imports these command scripts at startup, but the upstream Nix package omits them.
      ovis = packages.ovis.override {
        ovis-unwrapped = packages.ovis.unwrapped.overrideAttrs (old: {
          postInstall = (old.postInstall or "") + ''
            install -m644 integrations/cmd-chat.ts integrations/cmd-session.ts "$out/share/ovis/integrations/"
          '';
        });
      };
    }
    // final.lib.optionalAttrs codexNeedsOpenSSL {
      # Prefixed AWS-LC no longer provides openssl.pc for openssl-sys.
      codex = packages.codex.overrideAttrs (old: {
        buildInputs = old.buildInputs ++ [ final.openssl ];
      });
    };
}
