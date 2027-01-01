{ lib, pkgs, ... }:
let
  heic = pkgs.fetchurl {
    # The archive often refuses Nix with HTTP 429, so it comes second.
    urls = [
      "https://cdn.dynamicwallpaper.club/wallpapers/zt6aeujg1pn/Furina.heic"
      "https://web.archive.org/web/20240727142306if_/https://cdn.dynamicwallpaper.club/wallpapers/zt6aeujg1pn/Furina.heic"
    ];
    sha256 = "1n8ckyhkbsadilwx171kyw44ivp0z7dhz837p1f5jy3zh811bab6";
  };
  # GNOME's glycin rejects this HEIC (unspecified CICP primaries); it holds a dark (-1) and a light (-2) image.
  wallpaper = pkgs.runCommand "furina.jpg" { } ''
    ${lib.getBin pkgs.libheif}/bin/heif-dec --quiet -q 95 ${heic} furina.jpg
    mv furina-1.jpg $out
  '';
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
    };
  };

  home-manager.users.codgi = {
    codgician.codgi = {
      dev = {
        haskell.enable = true;
        nix.enable = true;
        rust.enable = true;
      };
      ghostty = {
        enable = true;
        package = pkgs.ghostty-gl33;
      };
      git.enable = true;
      mcp.enable = true;
      oh-my-pi.enable = true;
      gnome = {
        inherit wallpaper;
        favoriteApps = [
          "org.gnome.Nautilus.desktop"
          "firefox.desktop"
          "com.mitchellh.ghostty.desktop"
          "code.desktop"
        ];
      };
      pwsh.enable = true;
      ssh.enable = true;
      tmux.enable = true;
      vscode.enable = true;
      zsh.enable = true;
    };

    home.stateVersion = "26.11";
    home.packages = with pkgs; [
      screen
      binwalk
    ];
  };

  networking.networkmanager.enable = true;
  networking.hostId = "41182c40";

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
    virt-manager
  ];

  zramSwap.enable = true;

  networking.firewall.enable = false;

  system.stateVersion = "26.11";
}
