# Authelia

## authelia-mds3-blocks-startup

In Authelia 4.39, enabling WebAuthn FIDO metadata (`metadata.enabled = true`) fetches and validates the FIDO Alliance MDS3 blob during `StartupCheck()`. Even with `cache_policy: relaxed`, a missing, expired, or invalidly signed blob causes Authelia to abort startup rather than degrading gracefully, taking down SSO for the entire fleet.

- Context: 2026-12-27; Authelia 4.39.28 `internal/webauthn/metadata.go`
- Evidence: upstream `StartupCheck()` returns fatal error on cache miss, `p.update.Before(now)` expiry, or certificate validation failure (hit on 2026-08-27 when FIDO Alliance MDS3 served a revoked certificate chain, breaking Authelia startup on paimon)
