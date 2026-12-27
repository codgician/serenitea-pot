{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (pkgs.nur.repos.codgician)
    ambrosia
    mali-panvk
    qemu-reims-vgpu
    reims-ctl
    reims-vgpu
    ;

  # raiden-ei's directory is laid out as reims-ctl does it. config.cpio there has
  # the patches that the macOS on the disk boots with. @compass macos-on-libvirt
  raiden-ei-qemu = pkgs.writeShellScript "raiden-ei-qemu" ''
    images=/var/lib/libvirt/images/raiden-ei
    case "$*" in
      *"loader,file=$images/cache/boot.cpio"*)
        ${lib.getExe reims-vgpu.makeAmbrosiaBundle} "$images/cache/boot.cpio" \
          ${./raiden-ei.plist} "$images/config.cpio" || exit
        ;;
    esac
    exec ${lib.getExe qemu-reims-vgpu} "$@"
  '';

  # reims-ctl for that directory, as the user that QEMU runs as and that owns it:
  # `raiden-ei-ctl snapshot list raiden-ei`. @compass macos-guest-upgrade
  raiden-ei-ctl = pkgs.writeShellApplication {
    name = "raiden-ei-ctl";
    text = ''
      state=$(virsh -c qemu:///system domstate raiden-ei)
      if [ "$state" != "shut off" ]; then
        echo "raiden-ei is $state. Shut it down first." >&2
        exit 1
      fi
      exec sudo -u qemu-libvirtd env HOME=/var/lib/libvirt/images/raiden-ei/reims-ctl \
        ${lib.getExe reims-ctl} "$@"
    '';
  };
in
{
  codgician.virtualization.libvirt.enable = true; # @compass macos-on-libvirt
  environment.systemPackages = [
    raiden-ei-ctl
    reims-ctl
  ];

  virtualisation.libvirtd.qemu = {
    runAsRoot = false;
    # The devices are the GPU, its shared memory and the video decoder.
    # @compass reims-vgpu-compile-process
    verbatimConfig = ''
      seccomp_sandbox = 0
      cgroup_device_acl = [
        "/dev/null", "/dev/full", "/dev/zero",
        "/dev/random", "/dev/urandom",
        "/dev/ptmx", "/dev/kvm",
        "/dev/dri/renderD128", "/dev/udmabuf",
        "/dev/dma_heap/system", "/dev/video0"
      ]
    '';
  };
  users.users.qemu-libvirtd.extraGroups = [
    "kvm"
    "render"
    "video"
  ];

  # raiden-ei, a macOS machine. The MAC address is the one that its firmware
  # derives from the ECID.
  sops.secrets = {
    "raiden-ei-ecid" = { };
    "raiden-ei-mac" = { };
  };
  sops.templates."raiden-ei.xml" = {
    content =
      let
        values = {
          ecid = config.sops.placeholder."raiden-ei-ecid";
          firmware = "${ambrosia}/share/ambrosia/ambrosia.bin";
          mac = config.sops.placeholder."raiden-ei-mac";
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
      "/var/lib/libvirt/images/raiden-ei" = {
        d = directory;
        h.argument = "+C"; # no copy-on-write, for files created from then on
      };
      "/var/lib/libvirt/images/raiden-ei/cache".d = directory;
      "/var/lib/libvirt/images/raiden-ei/reims-ctl".d = directory;
    };

  virtualisation.libvirt.connections."qemu:///system".domains = [
    {
      definition = config.sops.templates."raiden-ei.xml".path;
      active = true;
      restart = false; # @compass macos-on-libvirt
    }
  ];

  # The machine joins the LAN through br0, which takes over the address of enp49s0.
  systemd.services.nixvirt = {
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
  };
  networking.networkmanager = {
    # @compass networkmanager-profiles-after-start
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
