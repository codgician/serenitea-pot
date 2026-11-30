{
  lib,
  outputs,
  pkgs,
  ...
}:
let
  name = "mkluksfixate";

  # Extract boot.initrd.luks.devices from all NixOS configurations at build time
  hostVolumes = lib.pipe outputs.nixosConfigurations [
    (lib.mapAttrs (
      _: cfg:
      lib.mapAttrsToList (volume: dev: "${volume}=${dev.device}") cfg.config.boot.initrd.luks.devices
    ))
    (lib.filterAttrs (_: volumes: volumes != [ ]))
  ];

  # Generate bash associative array entries
  hostVolumesStr = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (
      host: volumes: ''["${host}"]="${lib.concatStringsSep " " volumes}"''
    ) hostVolumes
  );

  # Reads `cryptsetup luksDump --dump-volume-key` on stdin and prints systemd's volume key id:
  # HMAC-SHA256(volume key, "cryptsetup:<name>:<LUKS UUID>"), as in src/shared/cryptsetup-util.c.
  keyId = pkgs.writeText "${name}-key-id.py" ''
    import hashlib
    import hmac
    import re
    import sys

    name = sys.argv[1]
    # systemd xescape()s these; refuse instead of reimplementing it.
    if any(c in ":\\" or not " " <= c <= "~" for c in name):
        sys.exit(f"volume name {name!r} needs escaping; not supported")

    dump = sys.stdin.read()
    uuid = re.search(r"^UUID:\s*(\S+)$", dump, re.M)
    bits = re.search(r"^MK bits:\s*(\d+)$", dump, re.M)
    mk = re.search(r"^MK dump:((?:\s+[0-9a-f]{2})+)", dump, re.M)
    if not (uuid and bits and mk):
        sys.exit("cannot parse cryptsetup luksDump --dump-volume-key output")
    key = bytes.fromhex("".join(mk.group(1).split()))
    if len(key) * 8 != int(bits.group(1)):
        sys.exit("volume key length does not match MK bits")

    prefix = f"cryptsetup:{name}:{uuid.group(1)}".encode()
    print(hmac.new(key, prefix, hashlib.sha256).hexdigest())
  '';

  defaultPcrs = "7";

  # Help text (kept at column 0 to avoid nix fmt confusion)
  helpText = ''
    ${name} - Pin LUKS volumes to their volume key and enroll TPM2 unlock

    USAGE: sudo ${name} [OPTIONS] [volume...]

    For each LUKS volume of this host (all by default, in name order),
    asks for its passphrase (reused for the next volume), prints the crypttab
    option systemd-cryptsetup uses to refuse any other volume key:

      <volume>: fixate-volume-key=<hex>

    and replaces its TPM2 key slots with one bound to the given PCRs. Passphrase
    and other key slots are kept. The passphrase and volume key only travel
    through pipes.

    WORKFLOW:
      1. Run on the target host: sudo nix run .#${name} -- --tpm2-pcrs 2+7
      2. Add each fixate-volume-key=<hex> to the volume's crypttabExtraOpts, rebuild

    OPTIONS:
      -h, --help          Show this help
      --tpm2-pcrs PCRS    PCRs for the TPM2 policy, systemd-cryptenroll syntax (default: ${defaultPcrs})
      --no-enroll         Only print fixate-volume-key lines; change nothing
      --yes               Do not ask for confirmation before enrolling
      --list              List configured volumes for this host

    CONFIGURED HOSTS:'';
in
{
  type = "app";
  meta = {
    description = "Compute LUKS fixate-volume-key values and enroll TPM2 unlock";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
    maintainers = with lib.maintainers; [ codgician ];
  };

  program = lib.getExe (
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = with pkgs; [
        coreutils
        cryptsetup
        python3
        systemd
      ];

      text = ''
        set -euo pipefail

        declare -A HOST_VOLUMES=(
          ${hostVolumesStr}
        )

        err() { echo "Error: $*" >&2; exit 1; }
        log() { echo "$*" >&2; }

        show_help() {
          cat >&2 <<'EOF'
        ${helpText}
        EOF
          for h in "''${!HOST_VOLUMES[@]}"; do echo "  $h: ''${HOST_VOLUMES[$h]}" >&2; done | sort
        }

        # Parse arguments
        pcrs="${defaultPcrs}"
        enroll=1
        assume_yes=0
        list_only=0
        selected=()

        while [[ $# -gt 0 ]]; do
          case $1 in
            -h|--help) show_help; exit 0 ;;
            --tpm2-pcrs) [[ $# -ge 2 ]] || err "--tpm2-pcrs needs a value"; pcrs="$2"; shift 2 ;;
            --no-enroll) enroll=0; shift ;;
            --yes) assume_yes=1; shift ;;
            --list) list_only=1; shift ;;
            -*) err "Unknown option: $1" ;;
            *) selected+=("$1"); shift ;;
          esac
        done

        # Get host's configured volumes
        hostname=$(uname -n)
        [[ -v "HOST_VOLUMES[$hostname]" ]] || err "Host '$hostname' has no boot.initrd.luks.devices configured"

        names=()
        devices=()
        # shellcheck disable=SC2206
        entries=(''${HOST_VOLUMES[$hostname]})
        for entry in "''${entries[@]}"; do
          volume=''${entry%%=*}
          if [[ ''${#selected[@]} -eq 0 || " ''${selected[*]} " == *" $volume "* ]]; then
            names+=("$volume")
            devices+=("''${entry#*=}")
          fi
        done

        if [[ "$list_only" -eq 1 ]]; then
          log "Host: $hostname"
          for entry in "''${entries[@]}"; do log "  ''${entry%%=*}: ''${entry#*=}"; done
          exit 0
        fi

        for volume in "''${selected[@]}"; do
          [[ " ''${names[*]} " == *" $volume "* ]] || err "Volume '$volume' not in boot.initrd.luks.devices for '$hostname'"
        done
        for i in "''${!names[@]}"; do
          [[ -r ''${devices[$i]} ]] || err "Cannot read ''${devices[$i]} (run as root)"
        done

        log "Host: $hostname"
        for i in "''${!names[@]}"; do log "  ''${names[$i]}: ''${devices[$i]}"; done
        if [[ "$enroll" -eq 1 ]]; then
          log "TPM2 key slots on these devices will be replaced by one bound to PCRs $pcrs; passphrase slots are kept."
          if [[ "$assume_yes" -eq 0 ]]; then
            read -r -p "Proceed? [y/N] " answer < /dev/tty
            [[ $answer == [yY] ]] || err "Aborted"
          fi
        fi

        passphrase=""
        results=()
        for i in "''${!names[@]}"; do
          volume=''${names[$i]}
          device=''${devices[$i]}

          # Reuse the last passphrase; ask again only when it fails here.
          for attempt in 1 2 3; do
            if [[ -z "$passphrase" ]]; then
              read -r -s -p "Passphrase for $volume ($device): " passphrase < /dev/tty
              echo >&2
            fi
            rc=0
            cryptsetup open --test-passphrase --key-file=- "$device" < <(printf '%s' "$passphrase") || rc=$?
            [[ $rc -eq 0 ]] && break
            [[ $rc -eq 2 ]] || err "cryptsetup failed on $device (exit $rc)"
            passphrase=""
            [[ $attempt -lt 3 ]] || err "No key available with this passphrase on $device"
          done

          id=$(
            cryptsetup luksDump --dump-volume-key --batch-mode --key-file=- "$device" < <(printf '%s' "$passphrase") |
              python3 ${keyId} "$volume"
          ) || err "Cannot compute the volume key id of $volume"
          results+=("$volume: fixate-volume-key=$id")

          if [[ "$enroll" -eq 1 ]]; then
            log "Enrolling TPM2 on $volume ($device)..."
            systemd-cryptenroll --wipe-slot=tpm2 --tpm2-device=auto --tpm2-pcrs="$pcrs" \
              --unlock-key-file=<(printf '%s' "$passphrase") "$device" ||
              err "TPM2 enrollment failed on $device"
          fi
        done
        passphrase=""

        if [[ "$enroll" -eq 1 ]]; then
          log ""
          log "Key slots now:"
          for i in "''${!names[@]}"; do
            log "''${names[$i]} (''${devices[$i]}):"
            systemd-cryptenroll "''${devices[$i]}" >&2
          done
        fi

        log ""
        printf '%s\n' "''${results[@]}"
      '';
    }
  );
}
