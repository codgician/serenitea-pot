{ outputs, lib, ... }:
let
  gpuDevs = [
    # GPU
    "/dev/dri"
    "/dev/nvidia-uvm"
    "/dev/nvidia-uvm-tools"
    "/dev/nvidia0"
    "/dev/nvidiactl"
  ];
  nahida = outputs.nixosConfigurations.nahida.config;
in
{
  containers.nahida = {
    allowedDevices = builtins.map (node: {
      inherit node;
      modifier = "rw";
    }) gpuDevs;

    autoStart = true;
    # Boot waits for nahida's ACME orders. The default of 1min kills it in the middle of one and
    # leaves its challenge records behind.
    timeoutStartSec = "30min";
    ephemeral = true;
    privateNetwork = true;
    interfaces = [ "enp193s0f0v1" ];

    path = nahida.system.build.toplevel;
    bindMounts = {
      "/lab" = {
        hostPath = "/fpool/lab";
        isReadOnly = false;
      };

      "/persist" = {
        hostPath = "/zroot/lab";
        isReadOnly = false;
      };

      # There could be information leakage, but acceptable
      # because we only run trusted code inside container.
      "/nix/var/log/nix" = {
        hostPath = "/nix/var/log/nix";
        isReadOnly = true;
      };

      # CUDA and the other libraries of paimon's driver
      "/run/opengl-driver" = {
        hostPath = "/run/opengl-driver";
        isReadOnly = true;
      };
    }
    // (lib.genAttrs gpuDevs (node: {
      hostPath = node;
      isReadOnly = false;
    }));
  };

  systemd.services."container@nahida" = {
    # So that long sessions in nahida survive a deployment. restartIfChanged = false would leave it
    # on a system that paimon may delete.
    reloadIfChanged = true;

    # Work in the lab runs out of memory before paimon does
    serviceConfig = {
      MemoryHigh = "88G";
      MemoryMax = "96G";
    };
  };
}
