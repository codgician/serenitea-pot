# Secrets

- `files/*.sops`: encrypted SOPS documents (binary format), one per secret.
- `files/terraform.json`: operator-only structured SOPS document for Terraform.
- `meta.nix`: operator-only files and expiry dates.
- `pubkeys.nix`: host and operator public keys.
- `.sops.yaml`: generated SOPS creation rules.

## Add a secret

Declare `sops.secrets.<name>` in the module that uses it (or list the file in
`meta.nix` if no host uses it), then stage it and create the document:

```bash
git add <module or meta.nix>
nix run .#secrets -- create <name>
```

## Edit, check and rekey

```bash
nix run .#secrets -- edit <name>
nix run .#secrets -- check
nix run .#secrets -- sync    # regenerate .sops.yaml
nix run .#secrets -- rekey   # update recipients after access changes
```

## Terraform

```bash
nix run .#secrets -- exec-env terraform.json -- terraform plan
```
