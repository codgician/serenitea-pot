---
date: 2026-12-27
facts: [grafana-rate-interval]
---

# grafana-dashboard-layout

**Choice.** Grafana dashboards let the reader move from a graph straight to what causes it. Where per-request detail exists, each category places its graphs or maps above a single detail list, with related fields as separate columns rather than multiple lists or a generic "metric" column. Global dashboard filters apply to every panel whose data shares that dimension (for nginx, virtual host distinguishes services). Unrelated metrics or metrics of vastly different magnitudes do not share a chart. Panels querying slower jobs (such as 1-minute nginx scrapes) set an explicit `interval` when sharing a fast Prometheus data source.

**Cost & rejected.** Keeping per-request attribution requires Loki alongside Prometheus so high-cardinality paths and client IPs stay out of Prometheus labels. Separate "endpoint attribution" sections, partial global filters, and multi-scale charts were rejected.
