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
    in
    packages
    # Takes zig from the stable set. @compass zig-0-16-clang-23
    // final.lib.optionalAttrs (packages ? herdr && final.stdenv.hostPlatform.isDarwin) rec {
      herdr = packages.herdr.override { inherit (final) zig_0_16; };
      herdr-core = packages.herdr-core.override { inherit (final) zig_0_16; };
      herdr-app = packages.herdr-app.override (old: {
        inherit herdr-core;
        buildPackages = old.buildPackages // {
          inherit (final) zig_0_16;
        };
      });
    }
    // final.lib.optionalAttrs (packages ? herdr-app && final.stdenv.hostPlatform.isLinux) {
      # zstd-sys links the system libzstd, which upstream omits from buildInputs on Linux.
      herdr-app = packages.herdr-app.overrideAttrs (old: {
        buildInputs = old.buildInputs ++ [ final.zstd ];
      });
    }
    // final.lib.optionalAttrs codexNeedsOpenSSL {
      # Prefixed AWS-LC no longer provides openssl.pc for openssl-sys.
      codex = packages.codex.overrideAttrs (old: {
        buildInputs = old.buildInputs ++ [ final.openssl ];
      });
    };
}
