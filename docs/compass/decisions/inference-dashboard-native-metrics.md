---
date: 2026-12-27
facts: [seppia-metric-meanings, grafana-rate-interval]
depends: [grafana-dashboard-layout]
---

# inference-dashboard-native-metrics

**Choice.** The Grafana dashboard of an inference server shows only what the server measures itself, in forms that cannot mislead: a value as exported, what a counter gained, the rate of a counter that grows steadily, a mean from a sum and its count, or a distribution in the server's own buckets. Each panel says what it counts and when, and metrics must be near real time: scraped every 2 s with Grafana's minimum interval set to match, never showing a counter that updates only on request completion as live throughput. It opens with the state of the whole server right now, which is what the owner looks for first; averages and totals since the start come last. The dashboard is read to judge speed and to choose limits, so a plausible number that means something else is worse than none.

**Cost & rejected.** We keep our own dashboards and have to check the meaning of the metrics again when a server is updated. Panels are missing where a server exports nothing suitable, such as the time to the first token in QEngine. The upstream dashboard for Seppia was rejected: it showed prompts at 35,000 tokens per second, because it spread whole prompts, cached tokens included, over the minute in which their requests finished, and it estimated percentiles between wide buckets.

**Reopen if.** An upstream dashboard avoids these mistakes.
