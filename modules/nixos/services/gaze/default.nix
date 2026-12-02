{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.codgician.services.gaze;
  gazePackages = inputs.gaze.packages.${pkgs.stdenv.hostPlatform.system};
  gnomeEnabled = config.codgician.services.gnome.enable;
  plasmaEnabled = config.codgician.services.plasma.enable;
  hyprlandEnabled = config.codgician.services.hyprland.enable;
  types = lib.types;
in
{
  options.codgician.services.gaze = {
    enable = lib.mkEnableOption "Gaze facial authentication.";

    package = lib.mkOption {
      type = types.package;
      default = gazePackages.gaze;
      defaultText = lib.literalExpression "inputs.gaze.packages.\${pkgs.stdenv.hostPlatform.system}.gaze";
      description = "The gaze package providing gazed, the CLI, and the PAM modules.";
    };

    gui = {
      enable = lib.mkEnableOption "the Gaze GTK4/Adwaita configuration GUI.";

      package = lib.mkOption {
        type = types.package;
        default = gazePackages.gaze-gui;
        defaultText = lib.literalExpression "inputs.gaze.packages.\${pkgs.stdenv.hostPlatform.system}.gaze-gui";
        description = "The gaze-gui package.";
      };
    };

    gnome = {
      extensionPackage = lib.mkOption {
        type = types.package;
        default = gazePackages.gaze-gnome-extension;
        defaultText = lib.literalExpression "inputs.gaze.packages.\${pkgs.stdenv.hostPlatform.system}.gaze-gnome-extension";
        description = "The gaze-gnome-extension package.";
      };

      gdmFaceLogin = lib.mkEnableOption "face authentication at the GDM login screen.";
    };

    cameras = {
      rgb = lib.mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "usb:13d3:5523";
        description = "RGB camera source (null uses Gaze's default \"primary\").";
      };

      ir = lib.mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "usb:13d3:5523";
        description = "Infrared camera source (e.g. \"usb:VVVV:PPPP\" or \"/dev/video2\").";
      };

      emitterEnabled = lib.mkEnableOption "driving the IR emitter during authentication.";
    };

    securityLevel = lib.mkOption {
      type = types.enum [
        "low"
        "medium"
        "high"
        "maximum"
      ];
      default = "medium";
      description = "Gaze security level; switching between low/medium and high/maximum requires re-enrolling faces.";
    };

    unlockGnomeKeyring = lib.mkEnableOption "TPM-backed GNOME Keyring auto-unlock after GDM face login.";
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !cfg.unlockGnomeKeyring || config.security.tpm2.enable;
        message = "codgician.services.gaze.unlockGnomeKeyring requires security.tpm2.enable.";
      }
      {
        assertion = !cfg.unlockGnomeKeyring || (gnomeEnabled && cfg.gnome.gdmFaceLogin);
        message = "codgician.services.gaze.unlockGnomeKeyring requires GNOME and codgician.services.gaze.gnome.gdmFaceLogin.";
      }
    ];

    services.gaze = {
      enable = true;
      inherit (cfg) package;
      # Keep config declarative so host camera and TPM/keyring settings stay applied across rebuilds.
      mutableConfig = false;

      gui = {
        inherit (cfg.gui) enable package;
      };

      gnome = lib.mkIf gnomeEnabled {
        enable = true;
        inherit (cfg.gnome) extensionPackage gdmFaceLogin;
        # Home Manager owns `org/gnome/shell` `enabled-extensions`; enabling Gaze's
        # system dconf user database would shadow it instead of merging.
        enableForUsers = false;
      };

      kde = lib.mkIf plasmaEnabled {
        lockScreen = true;
      };

      settings = {
        liveness.enabled = true;
        security.level = cfg.securityLevel;
        storage = {
          encrypt_templates = config.security.tpm2.enable;
          unlock_gnome_keyring = cfg.unlockGnomeKeyring;
        };
        cameras =
          lib.optionalAttrs (cfg.cameras.rgb != null) {
            inherit (cfg.cameras) rgb;
          }
          // lib.optionalAttrs (cfg.cameras.ir != null) {
            inherit (cfg.cameras) ir;
            emitter_enabled = cfg.cameras.emitterEnabled;
          };
      };
    };

    security.pam.services.hyprlock.gaze.enable = lib.mkIf hyprlandEnabled true;

    # Persist enrolled templates, TPM-sealed keys/keyring records, duress state, and downloaded ONNX models.
    codgician.system.impermanence.extraItems = [
      {
        path = "/var/lib/gaze";
        type = "directory";
        user = "root";
        group = "root";
        mode = "0700";
      }
      {
        path = "/var/cache/gaze";
        type = "directory";
        user = "root";
        group = "root";
        mode = "0755";
      }
    ];
  };
}
