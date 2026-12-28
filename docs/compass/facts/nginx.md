# nginx

## nginx-resolves-names-at-start

nginx looks up the host names of its upstreams when it loads its configuration, and does not start if one cannot be resolved. A `server` with `resolve` in an `upstream` that has a `zone` is looked up while nginx runs instead. Until that succeeds the requests that need it fail, those behind `auth_request` with a 500, and nginx keeps trying every few seconds.

- Context: 2026-12-28; nginx 1.31.11
- Evidence: `host not found in upstream "auth.codgician.me"` stopped nginx on paimon on 2026-12-28 and on nahida on 19 days since 2026-11-02; with `resolve`, a test instance started while its resolver was down and asked Authelia within 2 s after the resolver was back
