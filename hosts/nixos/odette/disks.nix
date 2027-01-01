{
  # mkluksfixate binds each volume to the PCR 15 value left by the volumes before it.
  # Repeated in every host on purpose: a disk layout is migrated one machine at a time.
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
            size = "40G";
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
                  "fixate-volume-key=330a086fd52961fb2d40e7d940cc5a72d5fb066428516a501f359382f3fe9a93"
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
                  "fixate-volume-key=b3e6c256b03a74180e96e011ea5c4bd29b2198477fff9ba44f12586cb0d192e6"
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
                      "space_cache=v2"
                    ];
                  };
                  "nix" = {
                    mountpoint = "/nix";
                    mountOptions = [
                      "compress=zstd"
                      "noatime"
                      "discard=async"
                      "space_cache=v2"
                    ];
                  };
                  "persist" = {
                    mountpoint = "/persist";
                    mountOptions = [
                      "compress=zstd"
                      "noatime"
                      "discard=async"
                      "space_cache=v2"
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
