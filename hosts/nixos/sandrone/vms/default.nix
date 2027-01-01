{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (pkgs) qemu-reims-vgpu-cix reims-ctl-cix;
  inherit (pkgs.nur.repos.codgician) ambrosia mali-panvk reims-vgpu-guest;

  # Laid out as reims-ctl does it. config.cpio there has the patches that the
  # macOS on the disk boots with. @compass macos-on-libvirt
  images = "/var/lib/libvirt/images/raiden-ei";

  # QEMU keeps reims-ctl's lock of the directory until it exits, so that neither
  # starts while the other uses the disk.
  raiden-ei-qemu = pkgs.writeShellScript "raiden-ei-qemu" ''
    images=${images}
    case "$*" in
      *"loader,file=$images/cache/boot.cpio"*)
        exec 9<> "$images/.reims-ctl-lock"
        if ! ${lib.getExe' pkgs.util-linux "flock"} --nonblock 9; then
          echo "raiden-ei-ctl is still working on the disk of raiden-ei" >&2
          exit 1
        fi
        ${lib.getExe reims-vgpu-guest.makeAmbrosiaBundle} "$images/cache/boot.cpio" \
          ${./raiden-ei.plist} ${config.sops.secrets."raiden-ei-identity".path} \
          "$images/config.cpio" || exit
        ;;
    esac
    exec ${lib.getExe qemu-reims-vgpu-cix} "$@"
  '';

  # reims-ctl for that directory, as the user that QEMU runs as and that owns it:
  # `raiden-ei-ctl snapshot list raiden-ei`. Before an upgrade, try the new macOS on
  # a copy of the disk. @compass macos-guest-upgrade @compass macos-timer-in-firmware
  raiden-ei-ctl = pkgs.writeShellApplication {
    name = "raiden-ei-ctl";
    text = ''
      state=$(virsh -c qemu:///system domstate raiden-ei)
      if [ "$state" != "shut off" ]; then
        echo "raiden-ei is $state. Shut it down first." >&2
        exit 1
      fi
      exec sudo -u qemu-libvirtd env HOME=${images}/reims-ctl \
        ${lib.getExe reims-ctl-cix} "$@"
    '';
  };
in
{
  # As on the other hosts with virtual machines. @compass macos-on-libvirt
  codgician.virtualization.libvirt.enable = true;
  environment.systemPackages = [
    raiden-ei-ctl
    reims-ctl-cix
  ];

  virtualisation.libvirtd.qemu = {
    runAsRoot = false;
    # The devices are the GPU, its shared memory, and the video decoder and encoder.
    # No sandbox: the GPU compiles large kernels in a process of its own, which libvirt's forbids.
    verbatimConfig = ''
      seccomp_sandbox = 0
      cgroup_device_acl = [
        "/dev/null", "/dev/full", "/dev/zero",
        "/dev/random", "/dev/urandom",
        "/dev/ptmx", "/dev/kvm",
        "/dev/dri/renderD128", "/dev/udmabuf",
        "/dev/dma_heap/system", "/dev/video0", "/dev/video1"
      ]
    '';
  };
  users.users.qemu-libvirtd.extraGroups = [
    "kvm"
    "render"
    "video"
  ];

  # raiden-ei, a macOS machine.
  sops.secrets."raiden-ei-ecid" = { };
  # Its serial numbers and addresses, as a configuration of the firmware's.
  # They never change, so that Apple sees the same Mac at every start.
  # @compass raiden-ei-poses-as-mac
  sops.secrets."raiden-ei-identity".owner = "qemu-libvirtd";
  sops.templates."raiden-ei.xml" = {
    content =
      let
        values = {
          ecid = config.sops.placeholder."raiden-ei-ecid";
          firmware = "${ambrosia}/share/ambrosia/ambrosia.bin";
          panvk = "${mali-panvk}/share/vulkan/icd.d/panfrost_icd.aarch64.json";
          qemu = "${raiden-ei-qemu}";
        };
      in
      lib.replaceStrings (map (name: "@${name}@") (lib.attrNames values)) (lib.attrValues values) (
        lib.readFile ./raiden-ei.xml
      );
    restartUnits = [ "nixvirt.service" ];
  };
  systemd.tmpfiles.settings."10-raiden-ei" =
    let
      directory = {
        user = "qemu-libvirtd";
        group = "qemu-libvirtd";
        mode = "0700";
      };
    in
    {
      ${images} = {
        d = directory;
        h.argument = "+C"; # no copy-on-write, for files created from then on
      };
      "${images}/cache".d = directory;
      "${images}/reims-ctl".d = directory;
      # A 4K screen of macOS is in more than the 1,024 pieces that udmabuf joins by default, and
      # every picture of it would be copied.
      "/sys/module/udmabuf/parameters/list_limit".w.argument = "4096";
    };

  virtualisation.libvirt.connections."qemu:///system".domains = [
    {
      definition = config.sops.templates."raiden-ei.xml".path;
      active = true;
      restart = false; # A restart would cut the power. @compass macos-on-libvirt
    }
  ];

  # Starts it again when QEMU has died. libvirt's on_crash covers only a panic in the guest, and
  # nothing but this hook hears of the rest. @compass raiden-ei-always-on
  virtualisation.libvirtd.hooks.qemu.raiden-ei = pkgs.writeShellScript "raiden-ei-hook" ''
    if [ "$1 $2 $4" = "raiden-ei release crashed" ]; then
      ${lib.getExe' config.systemd.package "systemctl"} restart --no-block raiden-ei-restart.service
    fi
  '';
  systemd.services.raiden-ei-restart = {
    description = "Start raiden-ei again after a crash";
    restartIfChanged = false;
    startLimitIntervalSec = 600;
    startLimitBurst = 5;
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true; # systemd forgets how often an inactive unit was started
      ExecStart = "${lib.getExe' config.virtualisation.libvirtd.package "virsh"} -c qemu:///system start raiden-ei";
      Restart = "on-failure";
      RestartSec = 10;
    };
  };
  systemd.sleep.settings.Sleep = {
    AllowSuspend = false;
    AllowHibernation = false;
    AllowHybridSleep = false;
    AllowSuspendThenHibernate = false;
  };

  # The machine joins the LAN through br0, which takes over the address of enp49s0.
  systemd.services.nixvirt = {
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
  };
  networking.networkmanager = {
    # Otherwise NetworkManager gives this interface a profile of its own before ours is loaded.
    settings.main.no-auto-default = "interface-name:enp49s0";

    ensureProfiles.profiles = {
      br0 = {
        connection = {
          id = "br0";
          type = "bridge";
          interface-name = "br0";
        };
        ethernet.cloned-mac-address = "00:48:54:20:69:8e";
        bridge.stp = false;
        ipv4.method = "auto";
        ipv6.method = "auto";
      };
      enp49s0.connection = {
        id = "enp49s0";
        type = "ethernet";
        interface-name = "enp49s0";
        controller = "br0";
        port-type = "bridge";
      };
    };
  };
}
