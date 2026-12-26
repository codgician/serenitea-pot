---
date: 2026-12-26
---

# checks-cover-what-hosts-miss

**Choice.** CI builds a check only for what evaluating the hosts does not already cover. A VM test runs in CI only when nothing but a running machine can catch the failure and a host depends on it; other VM tests run on demand. CI time is scarce.

**Cost & rejected.** A failure that only an on-demand test catches stays unnoticed until someone runs that test.
