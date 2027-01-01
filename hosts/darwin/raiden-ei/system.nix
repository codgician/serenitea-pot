{ pkgs, ... }:
{
  codgician = {
    system = {
      brew = {
        enable = true;
        casks = [
          # "bluebubbles" # cask temporarily disabled upstream
        ];
      };
      common.inChina = true;
    };

    users.codgi.enable = true;
  };

  system.primaryUser = "codgi";

  home-manager.users.codgi =
    { pkgs, ... }:
    {
      codgician.codgi = {
        dev.nix.enable = true;
        ghostty.enable = true;
        git.enable = true;
        pwsh.enable = true;
        ssh.enable = true;
        tmux.enable = true;
        zsh.enable = true;
      };

      home.stateVersion = "26.11";
      home.packages = with pkgs; [
        iperf3
        htop
        aria2
      ];
    };

  environment.systemPackages = with pkgs; [
    fastfetch
    openssl
  ];

  power.sleep.computer = "never"; # Other devices reach it at any time. @compass raiden-ei-always-on

  system.defaults = {
    dock = {
      largesize = 128;
      tilesize = 64;
      magnification = true;
      persistent-apps = [
        "/System/Applications/Apps.app"
        "/System/Cryptexes/App/System/Applications/Safari.app"
        "/System/Applications/Messages.app"
        "/System/Applications/FaceTime.app"
        "/System/Applications/Home.app"
        "/System/Applications/FindMy.app"
        "/System/Applications/Utilities/Terminal.app"
        "/System/Applications/App Store.app"
        "/System/Applications/System Settings.app"
        "/Applications/BlueBubbles.app"
      ];
    };

    loginwindow = {
      autoLoginUser = "codgi";
      SleepDisabled = true;
    };

    NSGlobalDomain = {
      AppleInterfaceStyle = "Dark";
      AppleInterfaceStyleSwitchesAutomatically = false;
      AppleTemperatureUnit = "Celsius";
      AppleMeasurementUnits = "Centimeters";
      AppleMetricUnits = 1;
    };

    CustomUserPreferences = {
      "com.apple.assistant.support"."Assistant Enabled" = false; # Siri

      # A blinking cursor on the lock screen holds back most of a wallpaper that moves, in Screen
      # Sharing's High Performance type. @compass macos-cursor-over-moving-wallpaper
      "com.apple.Accessibility".PrefersNonBlinkingCursorIndicator = true;
    };

    # It cannot upgrade itself. sandrone does that from outside. @compass macos-guest-upgrade
    SoftwareUpdate.AutomaticallyInstallMacOSUpdates = false;

    CustomSystemPreferences = {
      # It boots with patches made for the macOS on its disk, so nothing may replace macOS's own
      # code. @compass macos-on-libvirt
      "/Library/Preferences/com.apple.SoftwareUpdate" = {
        AutomaticDownload = false;
        CriticalUpdateInstall = false;
        SplatEnabled = false; # Background Security Improvements
      };

      # BlueBubbles needs this for its Private API. Removing the line does not undo it: set it to
      # false. @compass raiden-ei-partial-sip
      "/Library/Preferences/com.apple.security.libraryvalidation.plist".DisableLibraryValidation = true;
    };
  };

  system.stateVersion = 7;
}
