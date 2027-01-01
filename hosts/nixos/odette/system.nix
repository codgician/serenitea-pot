{
  config,
  lib,
  pkgs,
  ...
}:
let
  wallpaper =
    (pkgs.fetchurl {
      url = "https://media.githubusercontent.com/media/codgician/assets/refs/heads/main/images/wallpapers/genshin-luna-viii.jpg";
      sha256 = "sha256-VjoCRP8AENaUlItKCn2751GY+WtF0ncwcBWYuJHmCWE=";
    }).outPath;

  # ChatGPT desktop reads the LiteLLM user key as its OpenAI key.
  chatgpt = pkgs.llm-agents.chatgpt.overrideAttrs (old: {
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.makeWrapper ];
    postFixup = (old.postFixup or "") + ''
      wrapProgram "$out/bin/${old.meta.mainProgram}" \
        --run ${lib.escapeShellArg ''export OPENAI_API_KEY="$(< ${config.sops.secrets."litellm-user-api-key".path})"''}
    '';
  });
in
{
  sops.secrets = {
    "litellm-user-api-key".owner = "codgi";
    "nats-controller-seed".owner = "codgi";
  };

  codgician = {
    services = {
      nixos-vscode-server.enable = true;
      gnome.enable = true; # Chosen for the touch screen. @compass gnome-desktop
      rasdaemon.enable = true;
      steam.enable = true;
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
      # Against rootkits, not against someone who opens the machine.
      # @compass odette-boot-threat-model
      secure-boot.enable = true;
    };

    virtualization = {
      podman.enable = true;
      droidloom = {
        enable = true;
        gapps.enable = true;
      };
    };

    users.codgi = {
      enable = true;
      hashedPasswordSecret = "codgi-hashed-password";
    };
  };

  home-manager.users.codgi = {
    codgician.codgi = {
      antigravity-cli.enable = true;
      bilibili = {
        enable = true;
        gpuAcceleration = "intel";
      };
      claude-code.enable = true;
      dev = {
        haskell.enable = true;
        nix.enable = true;
        rust.enable = true;
      };

      ghostty.enable = true;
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
        touchScreen = true;
        favoriteApps = [
          "org.gnome.Nautilus.desktop"
          "microsoft-edge.desktop"
          "com.mitchellh.ghostty.desktop"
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

    # The pen button emits F14 (hardware.nix), which XKB maps to XF86Launch5.
    dconf.settings."org/gnome/shell/keybindings".show-screenshot-ui = [ "XF86Launch5" ];

    home.stateVersion = "26.11";
    home.packages =
      with pkgs;
      [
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
        chatgpt
        azure-cli
        musescore
      ]
      ++ (with pkgs.nur.repos.codgician; [
        pippin
        nanokvm-usb
      ]);
  };

  # For every network, also the link to jahoda. networkd would be a second manager for one cable,
  # and the sing-box module would then apply its settings for networkd here.
  networking.networkmanager = {
    enable = true;
    # Otherwise NetworkManager gives the link a profile of its own before ours is loaded.
    settings.main.no-auto-default = "interface-name:thunderbolt0";

    # Direct link to jahoda through the dock. The kernel creates the interface
    # only while the other end is connected.
    ensureProfiles.profiles.thunderbolt0 = {
      connection = {
        id = "thunderbolt0";
        type = "ethernet";
        interface-name = "thunderbolt0";
      };
      ethernet.mtu = 62000;
      ipv4 = {
        method = "manual";
        address1 = "172.16.0.2/24";
      };
      ipv6.method = "link-local";
    };
  };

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

  boot.zswap.enable = true;

  # Leave HibernateDelaySec unset: systemd hibernates on low battery, not a timer.
  services.logind.settings.Login = {
    HandleLidSwitch = "suspend-then-hibernate";
    HandleSuspendKey = "suspend-then-hibernate";
  };

  networking.firewall.enable = false;

  system.stateVersion = "26.11";
}
