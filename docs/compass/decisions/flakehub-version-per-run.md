---
date: 2026-12-29
principles: [low-mental-load]
facts: [flakehub-rolling-collisions]
---

# flakehub-version-per-run

**Choice.** Keep publishing on the `0.1.*` line, with the [GitHub Actions run ID](https://docs.github.com/en/actions/reference/workflows-and-actions/contexts#github-context) as the patch number. Each push gets a distinct version even if the branch history changes. Rerunning the same workflow run keeps its version.

**Cost & rejected.** Patch numbers are larger and no longer tell readers the commit count. Starting a new minor line would leave consumers following `0.1.*` behind and would not prevent the next collision.
