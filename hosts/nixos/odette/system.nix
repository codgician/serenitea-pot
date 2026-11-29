{ lib, pkgs, ... }:
let
  wallpaper =
    (pkgs.fetchurl {
      url = "https://media.githubusercontent.com/media/codgician/assets/refs/heads/main/images/wallpapers/genshin-luna-viii.jpg";
      sha256 = "sha256-VjoCRP8AENaUlItKCn2751GY+WtF0ncwcBWYuJHmCWE=";
    }).outPath;
in
{
  codgician = {
    services = {
      nixos-vscode-server.enable = true;
      gnome.enable = true;
      rasdaemon.enable = true;
      intune = {
        enable = true;
        mdatp.enable = true;
        printer = {
          enable = true;
          user = "shijiazhang";
        };
        vpn.enable = true;
      };
      sing-box = {
        enable = true;
        autoStart = false;
        clients.ss-lumidouce.enable = true;
        tun = {
          enable = true;
          outbound = "outbound-ss-lumidouce";
          stack = "mixed";
          routedRanges = [
            "0.0.0.0/0"
            "::/0"
          ];
        };
      };
    };

    system = {
      auto-upgrade.enable = true;
      common.audio.enable = true;
      impermanence.enable = true;
      secure-boot.enable = true;
    };

    virtualization.podman.enable = true;

    users.codgi = with lib.codgician; {
      enable = true;
      hashedPasswordAgeFile = getAgeSecretPathFromName "codgi-hashed-password";
    };
  };

  home-manager.users.codgi = {
    codgician.codgi = {
      antigravity = {
        enable = true;
        cli.enable = true;
      };
      bilibili = {
        enable = true;
        gpuAcceleration = "intel";
      };
      claude-code.enable = true;
      # codex = {
      #   enable = true;
      #   package = pkgs.codex-wrapped;
      # };
      dev = {
        haskell.enable = true;
        nix.enable = true;
        rust.enable = true;
      };

      pi-coding-agent.enable = true;
      git = {
        enable = true;
        directoryIdentities = {
          "~/Work/" = "work";
          "~/GitHub/" = "personal";
        };
        send-email.enable = true;
      };
      herdr.enable = true;
      mcp.enable = true;
      oh-my-pi = {
        enable = true;
        defaultProfile = "github-copilot";
      };
      gnome = {
        inherit wallpaper;
        favoriteApps = [
          "org.gnome.Nautilus.desktop"
          "microsoft-edge.desktop"
          "org.gnome.Console.desktop"
          "code.desktop"
          "teams-for-linux.desktop"
        ];
      };
      pwsh.enable = true;
      ssh.enable = true;
      teams-for-linux.enable = true;
      tmux.enable = true;
      vscode.enable = true;
      zsh.enable = true;
    };

    # Set Microsoft Edge as default browser
    xdg.mimeApps = {
      enable = true;
      defaultApplications = {
        "text/html" = "microsoft-edge.desktop";
        "x-scheme-handler/http" = "microsoft-edge.desktop";
        "x-scheme-handler/https" = "microsoft-edge.desktop";
        "x-scheme-handler/about" = "microsoft-edge.desktop";
        "x-scheme-handler/unknown" = "microsoft-edge.desktop";
      };
    };
    xdg.configFile."mimeapps.list".force = true;

    # Match odette's ELAN haptic touchpad preference (no tap-to-click).
    dconf.settings."org/gnome/desktop/peripherals/touchpad".tap-to-click = lib.mkForce false;

    home.stateVersion = "26.05";
    home.packages = with pkgs; [
      yubikey-manager
      yubico-piv-tool
      unstable.cider-2
      unstable.splayer-next
      telegram-desktop
      nextcloud-talk-desktop
      element-desktop
      discord
      voxtype-onnx
      moonlight-qt
      gimp
      kdePackages.cantor
      kdePackages.kalgebra
      drawy
      chatgpt-wrapped
      azure-cli
      # QCAD replaces Qt's plugin paths at startup; expose QtWayland in its own plugin directory.
      (unstable.qcad.overrideAttrs (old: {
        buildInputs = old.buildInputs ++ [ unstable.qt5.qtwayland ];
        postInstall = (old.postInstall or "") + ''
          for plugin in wayland-shell-integration wayland-graphics-integration-client wayland-decoration-client; do
            ln -s ${unstable.qt5.qtwayland.bin}/${unstable.qt5.qtbase.qtPluginPrefix}/$plugin $out/lib/plugins/$plugin
          done
        '';
      }))
    ];
  };

  networking.networkmanager.enable = true;

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.plymouth = {
    enable = true;
    theme = "nixos-bgrt";
    themePackages = [ pkgs.nixos-bgrt-plymouth ];
    # Auto-detected DeviceScale defaults to 2 on this 201 DPI panel, but
    # Plymouth only supports integer scaling, so pin it to 1 to keep boot
    # splash/prompt text a sane size.
    extraConfig = ''
      DeviceScale=1
    '';
  };

  i18n.supportedLocales = [
    "en_US.UTF-8/UTF-8"
    "zh_CN.UTF-8/UTF-8"
  ];

  # Already set by the common module; the second definition repeats both
  # entries in nix.conf.
  nix.settings.trusted-users = [
    "root"
    "@wheel"
  ];

  networking.hostId = "000de77e";

  environment.systemPackages = with pkgs; [
    google-chrome
    microsoft-edge
  ];

  zramSwap.enable = true;

  # Leave HibernateDelaySec unset: systemd hibernates on low battery, not a timer.
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend-then-hibernate";
    HandleSuspendKey = "suspend-then-hibernate";
  };

  networking.firewall.enable = false;

  system.stateVersion = "26.05";
}
