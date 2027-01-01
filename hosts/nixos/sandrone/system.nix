{ pkgs, ... }:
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
      gnome.enable = true; # The same desktop on every machine that has one. @compass gnome-desktop
      nixos-vscode-server.enable = true;
    };

    system = {
      auto-upgrade.enable = true;
      common = {
        audio.enable = true;
        inChina = true;
      };
      impermanence.enable = true;
      secure-boot.enable = true;
    };

    users.codgi = {
      enable = true;
      hashedPasswordSecret = "codgi-hashed-password";
      # Virtual machines share guest memory with the GPU through /dev/udmabuf.
      extraGroups = [ "kvm" ];
    };
  };

  home-manager.users.codgi = {
    codgician.codgi = {
      claude-code.enable = true;
      dev = {
        haskell.enable = true;
        nix.enable = true;
        rust.enable = true;
      };
      ghostty = {
        enable = true;
        package = pkgs.ghostty-gl33;
      };
      gnome = {
        inherit wallpaper;
        favoriteApps = [
          "org.gnome.Nautilus.desktop"
          "firefox.desktop"
          "com.mitchellh.ghostty.desktop"
          "code.desktop"
        ];
      };
      git.enable = true;
      herdr.enable = true;
      mcp.enable = true;
      oh-my-pi.enable = true;
      pwsh.enable = true;
      ssh.enable = true;
      tmux.enable = true;
      vscode.enable = true;
      zsh.enable = true;
    };

    home.stateVersion = "26.11";
    home.packages = with pkgs; [
      binwalk
    ];
  };

  networking.networkmanager.enable = true;

  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;
  boot.plymouth = {
    enable = true;
    theme = "nixos-bgrt";
    themePackages = [ pkgs.nixos-bgrt-plymouth ];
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

  environment.systemPackages = with pkgs; [
    firefox-bin
    google-chrome
    kitty
  ];

  boot.zswap.enable = true;

  networking.firewall.enable = false;

  system.stateVersion = "26.11";
}
