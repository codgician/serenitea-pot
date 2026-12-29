# FlakeHub

## flakehub-rolling-collisions

FlakeHub numbers rolling releases by commit count. It rejects a different revision with the same major, minor and patch, even when the revision in the build metadata differs. Rewriting a branch can reuse a published count.

- Context: 2026-12-29; FlakeHub rolling releases from GitHub Actions
- Evidence: [FlakeHub versioning](https://docs.determinate.systems/flakehub/concepts/semver/#rolling) and the [publisher's response to a reused version](https://github.com/codgician/serenitea-pot/actions/runs/52552659017/job/162598782057)
