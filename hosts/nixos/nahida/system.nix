{ pkgs, ... }:
{
  codgician = {
    services = {
      dsh-web = {
        enable = true;
        user = "codgi";
        reverseProxy.enable = true;
      };

      openvscode-server = {
        enable = true;
        user = "codgi";
        group = "users";
      };

      nginx = {
        enable = true;
        openFirewall = true;
      };

      nixos-vscode-server.enable = true;
    };

    system = {
      auto-upgrade.enable = false; # It upgrades with paimon. @compass hosts-follow-main
      common.inChina = true;
      impermanence.enable = true;
    };

    users.codgi = {
      enable = true;
      hashedPasswordSecret = "codgi-hashed-password";
    };
  };

  home-manager.users.codgi = {
    codgician.codgi = {
      claude-code.enable = true;
      codex.enable = true;
      dev = {
        dotnet.enable = true;
        nix.enable = true;
      };
      git.enable = true;
      github-copilot-cli.enable = true;
      mcp.enable = true;
      pi-coding-agent.enable = true;
      oh-my-pi.enable = true;
      pwsh.enable = true;
      ssh.enable = true;
      tmux.enable = true;
      zsh.enable = true;
    };

    home.stateVersion = "26.11";

    home.packages = with pkgs; [
      acpica-tools
      uefitool
      binwalk
    ];
  };

  # Use networkd
  networking.useNetworkd = true;

  # Enable nix-ld for lab environment
  programs.nix-ld.enable = true;

  system.stateVersion = "26.11";
}
