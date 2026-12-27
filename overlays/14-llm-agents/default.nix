{ inputs, system, ... }:

final: _prev: {
  llm-agents =
    let
      packages = inputs.llm-agents.packages.${system} or { };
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
    };
}
