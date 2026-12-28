# Grafana

## grafana-rate-interval

Grafana computes `$__rate_interval` from the Prometheus data source's configured `timeInterval`, not from each job's real scrape interval. When a shared data source sets `timeInterval: 2s` for fast inference jobs, panels querying 1-minute jobs (such as nginx) get windows with fewer than two samples and `rate()` silently returns no data unless those panels set their own `interval: "1m"`.

- Context: 2026-12-27; Grafana 13.3.3 and Prometheus on paimon
- Evidence: against `127.0.0.1:9090` over 6 h, `sum(rate(nginxlog_http_response_count_total[W]))` returned 0 points for W = 30s, 32s and 62s, and 721 points for 4m
- Probe: `curl -sG http://127.0.0.1:9090/api/v1/query --data-urlencode 'query=count(rate(nginxlog_http_response_count_total[32s]))'`
