# Secrets design

## Declarations

Access is pulled from host configurations; there is no central policy file.
A module that needs a secret declares it natively:

```nix
sops.secrets.grafana-admin-password.owner = "grafana";
sops.templates."litellm-env".content = ''
  LITELLM_MASTER_KEY=${config.sops.placeholder.litellm-master-key}
'';
```

Consumers read `config.sops.secrets.<name>.path` and
`config.sops.templates.<name>.path`. `sops.secrets.<name>.sopsFile` defaults to
`secrets/files/<name>.sops`, and the default format is binary.

Home Manager modules declare `codgician.secrets.files` and
`codgician.secrets.templates`; the users module defines those options and
bridges them to the system's `sops.secrets` and `sops.templates`, owned by that
user. Template content is a `ref: ...` function (`ref "<name>"`), whose secret
dependencies are discovered automatically. Home Manager consumers read paths
from `osConfig.sops.*`.

## Files and keys

- `secrets/files/*.sops`: one binary SOPS document per secret.
- `secrets/files/terraform.json`: operator-only structured document consumed by
  `sops exec-env`.
- `secrets/pubkeys.nix`: `hosts` (SSH host keys), `hostAge` (their age
  recipients, checked against `ssh-to-age`), `users.codgi` (operator
  `ssh-ed25519` key, used directly as recipient) and `loginKeys`.
- `secrets/meta.nix`: `operatorOnly` (files no host declares) and `expires`
  (checked by `nix run .#chkexp`).

Each file's recipients are every host whose configuration declares it, plus the
operator. `.sops.yaml` and the recipient stanzas in each document are generated
from that; removing a recipient takes effect only after `secrets rekey`.

## Evaluation checks

`modules/generic/system/secrets` asserts that:

- every declared file under `secrets/files/` is encrypted to all identities in
  `codgician.secrets.hosts`;
- every file is listed in `codgician.secrets.allowedSecrets`, when set;
- `neededForUsers` secrets are owned by `root:root`.

Hosts decrypt with their SSH host key; plaintext stays in RAM and never enters
the Nix store.

## Rescue ISO

The installer ISO sets `codgician.secrets.hosts` to every host it can boot, so
`secrets rekey` encrypts its secrets to all of them, and pins
`codgician.secrets.allowedSecrets` so enabling another module cannot widen
fleet-wide access. Activation starts only after `rescue unlock` links one of
those host keys (see [NixOS Recovery](./nixos-recovery.md)).

## Commands

- `secrets sync` regenerates `.sops.yaml`.
- `secrets check` verifies `pubkeys.nix`, `.sops.yaml`, undeclared or missing
  files, and recipients without decrypting.
- `secrets create <name>` creates a declared file.
- `secrets edit <name>` edits an existing file.
- `secrets rekey` runs `sops updatekeys` on files whose recipients drifted.
- `secrets exec-env <file> -- <command>` runs a command with a structured
  document as environment variables.
