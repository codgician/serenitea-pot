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
                  "fixate-volume-key=28b9991736fb47eb10a197e362f456b38d1b06db1f4046b3ed75a5d102d6b6ba"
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
                  "fixate-volume-key=3e64279c798279a998bce124a00f21d114b1400c02ed2dda3c698bf64ad7ffce"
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
