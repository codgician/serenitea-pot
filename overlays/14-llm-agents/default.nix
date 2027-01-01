{ inputs, system, ... }:

final: _prev: {
  llm-agents =
    let
      packages = inputs.llm-agents.packages.${system} or { };
    in
    packages
    # Takes zig from the stable set. With the clang 23 of nixpkgs-unstable, zig 0.16 does not build
    # on macOS: https://hydra.nixos.org/build/358386957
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
