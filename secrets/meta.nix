# Metadata that cannot be derived from host evaluations: @compass host-declared-secrets
# - `operatorOnly`: files encrypted only to the operator (not declared by any host).
# - `expires`: expiry dates checked by `nix run .#chkexp` (keyed by file relative to `secrets/files/`).
{
  operatorOnly = [
    "codex-openai-api-key.sops"
    "docker-pat.sops"
    "jellyfin-oidc-secret-authelia-main.sops"
    "kiosk-hashed-password.sops"
    "nats-extension-seed.sops"
    "proxmox-ve-oidc-secret-authelia-main.sops"
    "terraform.json"
    "wg-private-key-furina.sops"
    "wg-private-key-lumidouce.sops"
    "wg-private-key-qiaoying.sops"
  ];

  expires = {
    "terraform.json" = "2027-02-04"; # ARM_CLIENT_SECRET
    "claude-code-oauth-token.sops" = "2027-08-05";
    "github-access-token.sops" = "2027-03-05";
    "sasl-xoauth2.sops" = "2027-08-10";
  };
}
