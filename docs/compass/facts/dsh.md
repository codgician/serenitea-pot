# DeepSeek Harness (dsh)

## dsh-launch-token

dsh's web interface always requires its own authentication: each process generates a random launch token and prints a link that sets a 30-day session cookie. Its bundled token plugin has no option for a fixed token.

- Context: 2026-12-27; dsh 0.3.0-rc.5 from `llm-agents`
- Evidence: the packaged `dsh-host-authentication-token` README and `docs/config-catalog.md` expose only cookie lifetime and logout settings
