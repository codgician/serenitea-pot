{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
{
  boot = {
    initrd = {
      # With the firmware TPM, systemd-boot reports a TPM and initrd waits for
      # /dev/tpmrm0 before unlocking LUKS, so the fTPM driver must be here.
      # Leave phy_cix_usbdp out: without the display driver it turns the screen blank.
      availableKernelModules = [
        "optee"
        "tpm_ftpm_tee"
      ];
    };

    kernelModules = [
      "amvx" # CIX P1 VPU (Linlon v5276) — V4L2 M2M video accelerator.
      "aipu" # CIX P1 Zhouyi v3 NPU.
      "system_heap" # DMA-BUF heap the CIX VA-API driver allocates surfaces from.
    ];
    kernelParams = [
      "earlycon=pl011,mmio32,0x040d0000"
      "console=ttyAMA0,115200n8"
      # Keep the splash on DRM while early/kernel/systemd diagnostics remain
      # available on UART2/AP.
      "plymouth.ignore-serial-consoles"
      "rd.systemd.log_target=console"
      "rd.systemd.show_status=1"
      "systemd.log_target=console"
      # CIX P1 firmware leaves clocks lacking explicit Linux owners; without
      # this the common clock framework gates them off during bring-up.
      "clk_ignore_unused"
      # The aarch64 default CMA reservation (32 MiB, set by
      # CMA_SIZE_MBYTES in common-config.nix) is exhausted before
      # `linlondp` can allocate fbdev framebuffers
      "cma=512M"
    ];
    kernelPackages = pkgs.linuxPackages_7_3;
    kernelPatches = import ./kernel { inherit inputs lib pkgs; };
    extraModulePackages = with config.boot.kernelPackages; [
      cix-vpu-driver
      cix-npu-driver
    ];
  };

  # Mirror the stage-2 journal to UART2/AP. This captures service output that
  # is not emitted through printk while retaining the persistent journal.
  services.journald.settings.Journal = {
    ForwardToConsole = true;
    TTYPath = "/dev/ttyAMA0";
    MaxLevelConsole = "debug";
  };

  hardware.firmware = [ pkgs.nur.repos.codgician.cix-firmware ];

  # Enable OpenGL
  hardware.graphics = {
    enable = true;
    package = pkgs.mesa-panfrost;
    # Register the CIX VA-API back-end (`libcix_va_drv_video.so`) under
    # `/run/opengl-driver/lib/dri/`, the standard libva search path.
    # Apps then load it by name via `LIBVA_DRIVER_NAME=cix` (set
    # globally below).
    extraPackages = [ pkgs.nur.repos.codgician.cix-vaapi ];
  };

  # Make CIX the default VA-API driver for every libva client (mpv,
  # browsers, ffmpeg's vaapi backend, etc.). Apps that want a different
  # backend can still override per-invocation.
  environment.sessionVariables.LIBVA_DRIVER_NAME = "cix";

  # Panfrost reports only OpenGL 3.1 for this Mali-G720 without it; ghostty-gl33 needs 3.3.
  environment.sessionVariables.PAN_MESA_DEBUG = "gl3";

  # Silence the linlondp display engine's benign "err detect: ...
  # EMPTY|ACE0" flood. These are status-register snapshots the IRQ
  # handler reads during normal commit/flip activity, NOT real faults
  # (verified on hardware: AXIED=0, no TBU fault, fires at idle on a
  # 1080p output; a genuine underrun would set the separate URUN bit).
  # linlondp is a verbatim copy of mainline ARM `komeda`, which
  # classifies ACE0/IBSY as error-class and DRM_ERRORs them — a
  # known-noisy upstream behavior (cf. dri-devel 2022-07 "FLIP happened
  # but no pending commit"). `err_verbosity` is komeda's own debugfs
  # knob for exactly this; 0 disables event printing without touching
  # genuine probe/repair paths. A udev RUN re-applies it on every
  # linlondp bind because the value resets to the 0x0001 default on
  # driver re-probe (e.g. display reconfiguration) — a boot-time
  # oneshot would miss those. Verified the RUN reaches debugfs and
  # clears all five pipe instances.
  services.udev.extraRules = ''
    ACTION=="add|change", SUBSYSTEM=="platform", DRIVER=="linlondp", RUN+="${pkgs.runtimeShell} -c 'for f in /sys/kernel/debug/linlondp*/err_verbosity; do [ -w \"$$f\" ] && echo 0 > \"$$f\"; done'"
    # The CIX VA-API driver opens the system heap read-write for every surface.
    SUBSYSTEM=="dma_heap", KERNEL=="system", GROUP="video", MODE="0660"
    # nvtop reads GPU utilisation from fdinfo counters that panthor leaves off by default.
    ACTION=="add|bind|change", SUBSYSTEM=="platform", DRIVER=="panthor", ATTR{profiling}="3"
  '';

  # The CIX display engine owns the connected outputs; Panthor provides render
  # acceleration through the DRM render node.
  services.xserver.videoDrivers = [
    "modesetting"
  ];

  # Global packages
  environment.systemPackages = with pkgs; [
    lm_sensors
    smartmontools
    pciutils
    nvme-cli
    usbutils
    powertop
    nvtopPackages.panthor
    # CIX-patched ffmpeg as the system `ffmpeg`. Adds V4L2 M2M
    # decode/encode for the CIX P1 VPU on top of upstream 5.1.7;
    # nothing removed, so every existing `ffmpeg` invocation keeps
    # working and gains hardware acceleration when paired with
    # `-hwaccel vaapi` (with `LIBVA_DRIVER_NAME=cix` set above).
    nur.repos.codgician.cix-ffmpeg
    # `vainfo` confirms which VA-API driver libva picks up; `v4l2-ctl`
    # enumerates and probes the VPU's V4L2 M2M `/dev/video*` nodes.
    libva-utils
    v4l-utils
  ];

  # TPM
  security.tpm2 = {
    enable = true;
    pkcs11.enable = true;
  };

  hardware.enableRedistributableFirmware = true;

  fileSystems."/persist".neededForBoot = true;
}
