{ lib, fromUnstable, ... }:

lib.composeManyExtensions [
  (final: prev: {
    # cargoSetupHook requires system AWS-LC for aws-lc-sys >= 0.42;
    # SPlayer's OpenSSL dependency cannot provide that library.
    splayer-next = prev.splayer-next.overrideAttrs (old: {
      buildInputs = old.buildInputs ++ [ final.aws-lc ];
    });

    # Fix StartupWMClass (Cider -> cider) and broken makeWrapper escaping.
    # Upstream PR: https://github.com/NixOS/nixpkgs/pull/595957
    cider-2 = prev.cider-2.overrideAttrs (old: {
      installPhase =
        builtins.replaceStrings
          [
            ''"\$\{NIXOS_OZONE_WL:+\$\{WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true\}\}"''
          ]
          [
            ''"\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}"''
          ]
          old.installPhase;
      postFixup = (old.postFixup or "") + ''
        substituteInPlace $out/share/applications/cider-2.desktop \
          --replace-fail StartupWMClass=Cider StartupWMClass=cider
      '';
    });
  })

  (fromUnstable [
    "cider-2"
    "splayer-next"
    "prl-tools"
    "sing-box"
    "sing-geoip"
    "nexttrace"
    "zfs_unstable"
    "matrix-tuwunel"
    "looking-glass-client"
  ])
]
