{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.codgician.system.common;
  hasDesktop = config.codgician.system.capabilities.hasDesktop;
  manageHostVm = !config.boot.isContainer && !config.codgician.system.wsl.enable;
  pubKeys = import (lib.codgician.secretsDir + "/pubkeys.nix");
  configureNetworking =
    !(config ? proxmoxLXC) || !config.proxmoxLXC.enable || config.proxmoxLXC.manageNetwork;
in
{
  options.codgician.system.common = {
    audio.enable = lib.mkEnableOption "PipeWire audio stack";

    apparmor.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "AppArmor mandatory access control (enforcement with journald-visible logs).";
    };

    audit.enable = lib.mkOption {
      type = lib.types.bool;
      default = !config.boot.isContainer;
      defaultText = lib.literalExpression "!config.boot.isContainer";
      description = "Linux kernel audit subsystem and auditd userspace daemon.";
    };
  };

  # Defaults for every link of networkd, including those a host defines itself.
  # networkd turns mDNS off on each link whose file does not mention it.
  options.systemd.network.networks = lib.mkOption {
    type =
      with lib.types;
      attrsOf (submodule {
        config.networkConfig = lib.mkIf (cfg.enable && configureNetworking) (
          lib.mapAttrs (_: lib.mkDefault) {
            MulticastDNS = true;
            LLMNR = true;
            LLDP = true;
          }
        );
      });
  };

  config = lib.mkIf cfg.enable {
    # Use zstd compression for initrd to save ESP space
    boot.initrd.compressor = "zstd";

    # SSH in initrd for emergency remote access (e.g., disk unlock)
    # Usage: ssh -p 2222 root@<host> "zfs load-key <pool> && exit"
    # Enable per-host with: boot.initrd.network.ssh.enable = true;
    # The host key is public on purpose, so that every host can enable this without setup. Only
    # authorizedKeys lets anyone in, but someone on the network could pose as the host and catch
    # the passphrase.
    boot.initrd.network.ssh = {
      port = lib.mkDefault 2222;
      hostKeys = [ ./initrd_ssh_host_ed25519_key ];
      authorizedKeys = lib.mkDefault pubKeys.users.codgi;
    };

    # Console
    console = {
      font = "${pkgs.terminus_font}/share/consolefonts/ter-u16n.psf.gz";
      earlySetup = true;
      useXkbConfig = true;
    };

    systemd.services.systemd-vconsole-setup.unitConfig.After = "local-fs.target";

    # Set flake for auto upgrade
    system.autoUpgrade = {
      flake = "github:codgician/serenitea-pot";
      flags = [
        "--refresh"
        "--no-write-lock-file"
        "-L"
      ];
    };

    # Enable sandboxed nix builds and keep builds below interactive / primary workloads
    nix = {
      settings.sandbox = true;
      daemonCPUSchedPolicy = lib.mkDefault (if hasDesktop then "idle" else "batch");
      daemonIOSchedClass = lib.mkDefault (if hasDesktop then "idle" else "best-effort");
    };

    # Configure zsh
    programs.zsh = {
      enable = true;
      enableCompletion = true;
    };

    # Audio
    services.pipewire = lib.mkIf cfg.audio.enable {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
    };
    services.pulseaudio.enable = lib.mkIf cfg.audio.enable false;

    # Slow enough never to reach systemd's start limit. @compass dependencies-retry-at-runtime
    systemd.settings.Manager.DefaultRestartSec = "5s";

    # Enable resolved
    services.resolved = {
      enable = true;
      settings.Resolve = {
        MulticastDNS = true;
        Cache = "no-negative";
        LLMNR = true;
      };
    };

    # Enable mDNS on links of NetworkManager
    networking.networkmanager = {
      dns = "systemd-resolved";
      connectionConfig = {
        "connection.mdns" = "2";
      };
    };

    # Time zone.
    time.timeZone = "Asia/Singapore";

    # Locales
    i18n = {
      defaultLocale = "en_US.UTF-8";
      extraLocales = [ "zh_CN.UTF-8/UTF-8" ];
    };

    # Common global packages
    environment.systemPackages =
      (with pkgs; [
        ethtool
        vim
        fastfetch
        wget
        htop
        aria2
        ripgrep
        ripgrep-all
        iftop
        iperf3
        dnsutils
        inetutils
        net-tools
        sysstat
        exfatprogs
        config.boot.kernelPackages.cpupower
      ])
      ++ (lib.optionals pkgs.stdenv.hostPlatform.isx86 (
        with config.boot.kernelPackages;
        [
          turbostat
        ]
      ));

    # Fonts
    fonts = {
      fontconfig.enable = true;
      fontDir.enable = true;
      enableGhostscriptFonts = true;
    };

    # Use nftables for firewall
    networking.nftables.enable = true;

    # Open firewall for iperf3 and mDNS
    networking.firewall = {
      allowedTCPPorts = [ 5201 ];
      allowedUDPPorts = [
        5201
        5353
      ];
    };

    # Security
    users.mutableUsers = false;
    # Lock root unless another password mechanism is set
    users.users.root.hashedPassword = lib.mkIf (
      config.users.users.root.initialPassword == null
      && config.users.users.root.initialHashedPassword == null
      && config.users.users.root.password == null
      && config.users.users.root.hashedPasswordFile == null
    ) "!";
    nix.settings.trusted-users = [
      "root"
      "@wheel"
    ];

    security = {
      rtkit.enable = lib.mkIf cfg.audio.enable true;

      audit = {
        enable = cfg.audit.enable;
        backlogLimit = 8192;
      };

      auditd.enable = cfg.audit.enable;
      apparmor = {
        # NixOS automatically appends "apparmor" to `security.lsm` and sets
        # `apparmor=1` when enabled, so no manual `lsm=` wiring is needed.
        enable = cfg.apparmor.enable;
        packages = with pkgs; [ apparmor-profiles ];
        killUnconfinedConfinables = true;
      };

      sudo-rs = {
        enable = true;
        execWheelOnly = true;
        wheelNeedsPassword = false;
      };

      # fwupd-refresh.service runs as the headless `fwupd-refresh` system user,
      # which has no logind session. polkit therefore treats it as inactive and
      # denies `refresh-remote` (allow_inactive=no), causing the metadata refresh
      # to fail with "Failed to obtain auth". Grant this user the action explicitly.
      polkit = {
        enable = true;
        extraConfig = lib.mkIf config.services.fwupd.enable ''
          polkit.addRule(function(action, subject) {
            if (action.id == "org.freedesktop.fwupd.refresh-remote" &&
                subject.user == "fwupd-refresh") {
              return polkit.Result.YES;
            }
          });
        '';
      };
    };

    # systemd-boot common configurations
    boot.loader.systemd-boot =
      let
        # Lanzaboote replaces systemd-boot and installs none of these unsigned tools.
        tools = !config.codgician.system.secure-boot.enable;
      in
      {
        configurationLimit = 10;
        edk2-uefi-shell.enable = tools;
        memtest86.enable = tools && pkgs.stdenv.hostPlatform.isx86;
        netbootxyz.enable = tools;
      };

    # Enable fail2ban
    services.fail2ban.enable = config.networking.firewall.enable;

    # Limit journal size
    services.journald.settings.Journal = {
      SystemMaxUse = "1G";
      SystemMaxFileSize = "32M";
    };

    # OpenSSH
    services.openssh = {
      enable = true;
      openFirewall = true;
      settings.PasswordAuthentication = false;
      hostKeys = [
        {
          path = "/etc/ssh/ssh_host_ed25519_key";
          rounds = 100;
          type = "ed25519";
        }
        {
          bits = 4096;
          path = "/etc/ssh/ssh_host_rsa_key";
          openSSHFormat = true;
          rounds = 100;
          type = "rsa";
        }
      ];
    };

    # Natural scrolling
    services.libinput = {
      mouse.naturalScrolling = true;
      touchpad.naturalScrolling = true;
    };

    # Some programs need SUID wrappers, can be configured further or are
    # started in user sessions.
    programs = {
      mtr.enable = true;
      gnupg.agent.enable = true;
      ssh.startAgent = lib.mkIf (!config.services.gnome.gcr-ssh-agent.enable) true;
    };

    security.pam.sshAgentAuth.enable = true;

    # Tune compressed swap defaults without disturbing server/ZFS/container/WSL hosts.
    zramSwap.memoryPercent = lib.mkIf (manageHostVm && hasDesktop && config.zramSwap.enable) (
      lib.mkDefault 100
    );

    boot.kernel.sysctl = lib.mkIf manageHostVm (
      lib.mkMerge [
        (lib.mkIf config.zramSwap.enable {
          # zram sits in RAM with zero seek cost, so swap readahead only wastes CPU.
          "vm.page-cluster" = lib.mkDefault 0;
        })
        (lib.mkIf (hasDesktop && config.zramSwap.enable) {
          # Prefer compressing cold desktop anonymous pages over evicting file cache.
          "vm.swappiness" = lib.mkDefault 150;
        })
        (lib.mkIf (hasDesktop && config.boot.zswap.enable) {
          "vm.swappiness" = lib.mkDefault 100;
          "vm.page-cluster" = lib.mkDefault 0;
        })
      ]
    );

    # Protect interactive desktop sessions from memory/CPU starvation and OOM stalls.
    # Ancestor chain uses the same MemoryLow percentage so memory_recursiveprot cannot
    # leak excess parent protection into app.slice.
    systemd.slices = lib.mkIf hasDesktop {
      "user".sliceConfig.MemoryLow = lib.mkDefault "5%";
      "user-" = {
        overrideStrategy = "asDropin";
        sliceConfig.MemoryLow = lib.mkDefault "5%";
      };
    };
    systemd.services."user@" = lib.mkIf hasDesktop {
      serviceConfig.MemoryLow = lib.mkDefault "5%";
    };
    systemd.user.slices = lib.mkIf hasDesktop {
      "session".sliceConfig = {
        MemoryLow = lib.mkDefault "5%";
        CPUWeight = lib.mkDefault 500;
      };
      # Monitor only user-owned app/background slices so session.slice is never
      # targeted and oomd ownership checks match without root-level enableUserSlices.
      "app".sliceConfig = {
        ManagedOOMMemoryPressure = lib.mkDefault "kill";
        ManagedOOMMemoryPressureLimit = lib.mkDefault "80%";
      };
      "background".sliceConfig = {
        CPUWeight = lib.mkDefault 30;
        ManagedOOMMemoryPressure = lib.mkDefault "kill";
        ManagedOOMMemoryPressureLimit = lib.mkDefault "80%";
      };
    };

    # 26.11 defaults this to `false` for new installs; force-import on every host.
    boot.zfs.forceImportRoot = lib.mkIf config.boot.zfs.enabled (lib.mkDefault true);

    # ZFS common configurations
    services.zfs = lib.mkIf config.boot.zfs.enabled {
      autoScrub.enable = true;
      autoSnapshot.enable = true;
      expandOnBoot = "all";
      trim.enable = true;
      zed = {
        enableMail = config.codgician.services.postfix.enable;
        settings = {
          ZED_EMAIL_ADDR = lib.mkIf config.codgician.services.postfix.enable config.codgician.services.postfix.operator;
          ZED_NOTIFY_INTERVAL_SECS = 60 * 10;
          ZED_NOTIFY_VERBOSE = true;

          ZED_USE_ENCLOSURE_LEDS = true;
          ZED_SCRUB_AFTER_RESILVER = true;
        };
      };
    };
  };
}
