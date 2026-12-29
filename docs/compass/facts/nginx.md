# nginx

## nginx-resolves-names-at-start

nginx looks up the host names of its upstreams when it loads its configuration, and does not start if one cannot be resolved. A `server` with `resolve` in an `upstream` that has a `zone` is looked up while nginx runs instead. Until that succeeds the requests that need it fail, those behind `auth_request` with a 500, and nginx keeps trying every few seconds.

- Context: 2026-12-28; nginx 1.31.11
- Evidence: `host not found in upstream "auth.codgician.me"` stopped nginx on paimon on 2026-12-28 and on nahida on 19 days since 2026-11-02; with `resolve`, a test instance started while its resolver was down and asked Authelia within 2 s after the resolver was back

## nginx-error-log-fixed-format

nginx's `error_log` directive sets only a destination and a severity threshold; it has no format or redaction template. When an upstream connection is refused, unreachable or times out, nginx logs the failure at `error` level together with the full unredacted `request` line and `upstream` URL, including query parameters and path tokens, even when `access_log` is turned off. Setting `error_log ... crit;` on that `server` block suppresses `error`-level upstream failures while keeping `502` and `504` records in the access log.

- Context: 2026-12-29; nginx 1.31.11
- Evidence: upstream connection-refused and connect-timeout probes wrote the full `?guid=` query twice into `error_log` with `access_log off;`, and wrote zero lines with `error_log ... crit;` while still logging `502` and `504` to `access_log`
