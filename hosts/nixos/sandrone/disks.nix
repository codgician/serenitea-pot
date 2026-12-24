{
  # mkluksfixate binds each volume to the PCR 15 value left by the volumes before it.
  boot.initrd.systemd.services = {
    "systemd-cryptsetup@cryptswap" = {
      overrideStrategy = "asDropin";
      after = [ "systemd-cryptsetup@crypted.service" ];
    };
    # The swap device appears before its key is measured, and resuming would skip that.
    systemd-hibernate-resume = {
      overrideStrategy = "asDropin";
      after = [ "systemd-cryptsetup@cryptswap.service" ];
    };
  };

  disko.devices.disk = {
    main = {
      device = "/dev/nvme0n1";
      type = "disk";
      content = {
        type = "gpt";
        partitions = {
          boot = {
            size = "1M";
            type = "EF02";
          };
          esp = {
            size = "1G";
            type = "EF00";
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
              mountOptions = [ "umask=0077" ];
            };
          };
          # Enroll TPM2 and get fixate-volume-key: sudo nix run .#mkluksfixate
          swap = {
            size = "72G";
            content = {
              type = "luks";
              name = "cryptswap";
              extraFormatArgs = [
                "--cipher"
                "aes-xts-plain64"
              ];
              settings = {
                allowDiscards = true;
                crypttabExtraOpts = [
                  "tpm2-device=auto"
                  "tpm2-measure-pcr=yes"
                ];
              };
              content = {
                type = "swap";
                discardPolicy = "both";
                resumeDevice = true;
              };
            };
          };
          root = {
            size = "100%";
            content = {
              type = "luks";
              name = "crypted";
              extraFormatArgs = [
                "--cipher"
                "aes-xts-plain64"
              ];
              settings = {
                allowDiscards = true;
                crypttabExtraOpts = [
                  "tpm2-device=auto"
                  "tpm2-measure-pcr=yes"
                ];
              };
              content = {
                type = "btrfs";
                extraArgs = [ "-f" ];
                subvolumes = {
                  "root" = {
                    mountpoint = "/";
                    mountOptions = [
                      "compress=zstd"
                      "noatime"
                      "discard=async"
                    ];
                  };
                  "nix" = {
                    mountpoint = "/nix";
                    mountOptions = [
                      "compress=zstd"
                      "noatime"
                      "discard=async"
                    ];
                  };
                  "persist" = {
                    mountpoint = "/persist";
                    mountOptions = [
                      "compress=zstd"
                      "noatime"
                      "discard=async"
                    ];
                  };
                };
              };
            };
          };
        };
      };
    };
  };
}
