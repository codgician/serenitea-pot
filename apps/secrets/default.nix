{
  lib,
  pkgs,
  outputs,
  ...
}:
let
  name = "secrets";
  secretsDir = lib.codgician.secretsDir;
  pubkeys = import (secretsDir + "/pubkeys.nix");
  meta = import (secretsDir + "/meta.nix");
  filesPrefix = toString secretsDir + "/files/";

  consumers =
    builtins.attrValues outputs.nixosConfigurations
    ++ builtins.attrValues outputs.darwinConfigurations
    ++ [ outputs.packages.x86_64-linux.installer-iso.passthru.isoSystem ];

  # Only `toString sopsFile`: hashing or interpolating it would require the
  # file on disk, which `create` runs before.
  consumerFiles =
    consumer:
    let
      hosts = consumer.config.codgician.secrets.hosts;
      files = lib.pipe (builtins.attrValues consumer.config.sops.secrets) [
        (map (s: toString s.sopsFile))
        (builtins.filter (lib.hasPrefix filesPrefix))
        (map (lib.removePrefix filesPrefix))
        lib.unique
      ];
    in
    map (file: { ${file} = hosts; }) files;

  hostsByFile = lib.zipAttrsWith (
    _: hostLists: lib.sort builtins.lessThan (lib.unique (lib.concatLists hostLists))
  ) (lib.concatMap consumerFiles consumers ++ map (file: { ${file} = [ ]; }) meta.operatorOnly);

  hostRecipient =
    host:
    pubkeys.hostAge.${host}
      or (throw "secrets: host ${host} has no hostAge entry in secrets/pubkeys.nix");

  documents = lib.mapAttrs' (
    file: hosts:
    lib.nameValuePair "files/${file}" {
      inherit hosts;
      recipients = map hostRecipient hosts ++ pubkeys.users.codgi;
    }
  ) hostsByFile;

  policyFile = pkgs.writeText "sops-policy.json" (
    builtins.toJSON {
      inherit (pubkeys) hosts hostAge users;
      inherit documents;
    }
  );

  sopsYaml = pkgs.writeText "sops.yaml" (
    "creation_rules:\n"
    + lib.concatStrings (
      lib.mapAttrsToList (
        path: document:
        "  - path_regex: ^${lib.escapeRegex path}$\n"
        + "    key_groups:\n"
        + "      - age:\n"
        + lib.concatMapStrings (recipient: "          - ${recipient}\n") document.recipients
      ) documents
    )
  );
in
{
  type = "app";
  meta = {
    description = "Manage SOPS secrets with recipients derived from host configurations";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ codgician ];
  };

  program = lib.getExe (
    pkgs.writeShellApplication {
      inherit name;
      # jq filters use `$var` inside single quotes.
      excludeShellChecks = [ "SC2016" ];
      runtimeInputs = with pkgs; [
        coreutils
        diffutils
        git
        jq
        openssh
        sops
        ssh-to-age
      ];

      text = ''
        set -euo pipefail

        err() { echo "Error: $*" >&2; exit 1; }
        log() { echo "$*" >&2; }

        policy_file=${policyFile}
        sops_yaml=${sopsYaml}
        root="$(git rev-parse --show-toplevel)"
        secrets="$root/secrets"

        # <name> -> path relative to secrets/files/.
        resolve() {
          local arg="''${1:-}"
          [[ "$arg" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || err "invalid secret name: '$arg'"
          case "$arg" in
            *.sops | *.json) printf '%s\n' "$arg" ;;
            *) printf '%s.sops\n' "$arg" ;;
          esac
        }

        declared() { jq -e --arg p "files/$1" '.documents | has($p)' "$policy_file" >/dev/null; }

        expected_recipients() { jq -r --arg p "$1" '.documents[$p].recipients[]' "$policy_file" | sort -u; }
        actual_recipients() { jq -r '.sops.age[]?.recipient' "$secrets/$1" | sort -u; }
        recipients_drift() { [ "$(actual_recipients "$1")" != "$(expected_recipients "$1")" ]; }

        sops_edit() {
          local path=$1
          local tmpdir="''${XDG_RUNTIME_DIR:-''${TMPDIR:-/tmp}}"
          case "$path" in
            *.json) TMPDIR="$tmpdir" sops edit "$path" ;;
            *) TMPDIR="$tmpdir" sops edit --input-type binary --output-type binary "$path" ;;
          esac
        }

        # Decrypting again would prompt for the passphrase a second time.
        can_decrypt_silently() {
          [ -n "''${SOPS_AGE_KEY:-}''${SOPS_AGE_KEY_FILE:-}''${SOPS_AGE_KEY_CMD:-}" ] && return 0
          local key="''${SOPS_AGE_SSH_PRIVATE_KEY_FILE:-$HOME/.ssh/id_ed25519}"
          [ -f "$key" ] && ssh-keygen -y -P "" -f "$key" >/dev/null 2>&1
        }

        warn_trailing_newline() {
          local path=$1
          case "$path" in *.sops) ;; *) return ;; esac
          if ! can_decrypt_silently; then
            log "Note: skipped trailing-newline check (SSH key is passphrase-protected)"
            return
          fi
          if sops decrypt --input-type binary --output-type binary "$secrets/$path" |
            jq -Rse '(split("\n") | length) == 2 and endswith("\n")' >/dev/null; then
            log "WARNING: $path is a single line ending in a newline; most consumers read it verbatim"
          fi
        }

        sync_policy() {
          install -m 644 "$sops_yaml" "$secrets/.sops.yaml"
          git -C "$root" add secrets/.sops.yaml
          log "Generated secrets/.sops.yaml"
        }

        check_policy() {
          local drift=0 host key expected actual path
          cd "$secrets"

          while IFS=$'\t' read -r host key; do
            expected="$(jq -r --arg h "$host" '.hostAge[$h] // empty' "$policy_file")"
            actual="$(printf '%s\n' "$key" | ssh-to-age 2>/dev/null)" || actual=
            if [ -z "$actual" ] || [ "$actual" != "$expected" ]; then
              log "DRIFT: pubkeys.hostAge.$host does not match ssh-to-age of pubkeys.hosts.$host"
              drift=1
            fi
          done < <(jq -r '.hosts | to_entries[]
            | [.key, (.value | map(select(startswith("ssh-ed25519"))) | first // "")] | @tsv' "$policy_file")
          while IFS= read -r host; do
            log "DRIFT: pubkeys.hostAge.$host has no matching pubkeys.hosts entry"
            drift=1
          done < <(jq -r '(.hostAge | keys) - (.hosts | keys) | .[]' "$policy_file")

          if ! cmp -s .sops.yaml "$sops_yaml"; then
            log "DRIFT: secrets/.sops.yaml is stale; run '${name} sync'"
            drift=1
          fi

          shopt -s nullglob
          local -a on_disk=(files/*)
          while IFS= read -r path; do
            [ -n "$path" ] || continue
            log "DRIFT: $path is not declared by any host module or secrets/meta.nix"
            drift=1
          done < <(comm -23 <(printf '%s\n' "''${on_disk[@]}" | sort) \
            <(jq -r '.documents | keys[]' "$policy_file" | sort))

          while IFS= read -r path; do
            if [ ! -f "$path" ]; then
              log "MISSING: $path is declared but does not exist; run '${name} create ''${path#files/}'"
              drift=1
            elif recipients_drift "$path"; then
              log "DRIFT: $path recipients differ from policy; run '${name} rekey'"
              drift=1
            else
              log "OK: $path"
            fi
          done < <(jq -r '.documents | keys[]' "$policy_file")

          [ "$drift" -eq 0 ] || err "secrets policy drift detected"
        }

        create_secret() {
          local rel status=0
          rel="$(resolve "''${1:-}")"
          declared "$rel" || err "files/$rel is not declared by any host module or secrets/meta.nix"
          [ ! -e "$secrets/files/$rel" ] || err "files/$rel already exists; use '${name} edit'"
          sync_policy
          # sops encrypts a new file with the creation rule; no private key needed.
          (cd "$secrets" && sops_edit "files/$rel") || status=$?
          [ -f "$secrets/files/$rel" ] || err "files/$rel was not created (sops exited with $status)"
          warn_trailing_newline "files/$rel"
          git -C "$root" add "secrets/files/$rel"
        }

        edit_secret() {
          local rel status=0
          rel="$(resolve "''${1:-}")"
          [ -f "$secrets/files/$rel" ] || err "files/$rel does not exist; use '${name} create'"
          (cd "$secrets" && sops_edit "files/$rel") || status=$?
          # 200: file has not been modified.
          case "$status" in
            0) ;;
            200) return ;;
            *) exit "$status" ;;
          esac
          warn_trailing_newline "files/$rel"
          git -C "$root" add "secrets/files/$rel"
        }

        rekey_secrets() {
          local path
          local -a drifted=()
          [ $# -eq 0 ] || err "usage: ${name} rekey"
          sync_policy
          while IFS= read -r path; do
            [ -f "$secrets/$path" ] && recipients_drift "$path" && drifted+=("$path")
          done < <(jq -r '.documents | keys[]' "$policy_file")
          if [ ''${#drifted[@]} -eq 0 ]; then
            log "No recipient drift"
          else
            log "Rekeying: ''${drifted[*]}"
            (cd "$secrets" && sops updatekeys --yes "''${drifted[@]}")
            git -C "$root" add secrets/files
          fi
          check_policy
        }

        exec_environment() {
          local file="''${1:-}" command
          [ -n "$file" ] || err "usage: ${name} exec-env <file> -- <command> [args...]"
          shift
          [ "''${1:-}" = -- ] || err "missing -- before command"
          shift
          [ $# -gt 0 ] || err "missing command"
          [ -f "$secrets/files/$file" ] || err "unknown secret file: $file"
          printf -v command '%q ' "$@"
          sops exec-env "$secrets/files/$file" "$command"
        }

        show_help() {
          cat >&2 <<'EOF'
        secrets - manage SOPS secrets under secrets/files/

        Usage:
          secrets sync                    regenerate secrets/.sops.yaml
          secrets check                   verify pubkeys, .sops.yaml and recipients
          secrets create <name>           create files/<name>.sops (or <name>.json)
          secrets edit <name>             edit files/<name>.sops (or <name>.json)
          secrets rekey                   update recipients of drifted files
          secrets exec-env <file> -- <command> [args...]
        EOF
        }

        [ $# -gt 0 ] || { show_help; exit 1; }
        command_name=$1
        shift
        case "$command_name" in
          sync) sync_policy ;;
          check) check_policy ;;
          create) create_secret "$@" ;;
          edit) edit_secret "$@" ;;
          rekey) rekey_secrets "$@" ;;
          exec-env) exec_environment "$@" ;;
          -h | --help) show_help ;;
          *) err "unknown command: $command_name" ;;
        esac
      '';
    }
  );
}
