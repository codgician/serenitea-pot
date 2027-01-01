# AGENTS.md

Nix flake managing NixOS and macOS (nix-darwin) hosts.

## Commands

```bash
nix develop -c $SHELL    # Dev shell
nix fmt                  # Format code
nix flake check          # Validate
nix develop .#repl       # Debug REPL
nix develop .#terraform  # Terraform management
```

## Layout

- `hosts/{nixos,darwin}/<name>/`: one folder per host. `default.nix` is its manifest `{ system; cudaSupport ? false; stable ? true; modules = [ … ]; }` (`cudaSupport` on NixOS only); the order of `modules` decides how lists merge, so keep it. `stable = false` moves the host to nixpkgs-unstable, darwin-unstable and home-manager-unstable; these inputs stay even when no host uses them
- `modules/{generic,nixos,darwin}/`: modules under `codgician.*`, loaded on every host of their class
- `hm-modules/codgi/{generic,nixos,darwin}/<name>/`: Home Manager modules under `codgician.codgi.<name>`
- `overlays/`, `lib/` (`lib.codgician.zone` is the DNS zone), `secrets/meta.nix`, `packages/terraform-config/` (Terranix), `tests/`: `checks.<system>.*`, which CI builds, and `legacyPackages.<system>.vmTests.*`, NixOS VM tests run on demand

What a host runs: the `enable` lines in its files.

**Before you edit anything under `modules/`, `hm-modules/` or `overlays/`, or publish or move a service, read `modules/AGENTS.md`.**

## Compass

This repository records its goals, principles, facts, decisions and specs in `docs/compass/` with [Compass](https://github.com/codgician/compass).

- Before changing behavior, use the `compass` skill and read `docs/compass/goals.md`, `docs/compass/principles.md`, and the decisions and specs you touch. The principles decide where a value belongs.
- What someone has to know when they change certain code is a comment there, in words. Records hold what nobody would see there: goals and priorities, demands and conventions for other code, what was ruled out, and promises to others. Do not repeat records in this file or in other Markdown.
- Older READMEs and `AGENTS.md` files still hold reasons, and some are out of date. When you change what one explains, check it and move it to a comment or a record. Do not move others in passing.
- Before handing off, run `.agents/skills/compass/scripts/compass check`.

## Rules

### NEVER

- Commit without user request
- Reference secrets by path (`"/run/secrets/..."`); use `config.sops.secrets.<name>.path` or `config.sops.templates.<name>.path` (`osConfig.sops.*` in Home Manager)
- Write raw `.tf` files, or `${...}` interpolation in Terranix (use `config.resource.X.Y "attr"`)
- Build a host other than through its folder and manifest under `hosts/`
- Add a table of facts no module owns, a named group of hosts (in `secrets/` or anywhere else), an option whose default depends on the host name, or a file shared between hosts
- Type the zone in new Nix code; use `lib.codgician.zone`
- Use `config.services.*` where `config.codgician.*` exists
- Create or edit any `*.md` file outside `docs/compass/`, unless the user asks for it or the Other Markdown section allows it

### ALWAYS

- `git add` before `nix eval`/`nix build` (flakes only see tracked files)
- `nix fmt` before presenting changes
- Show the output of the command that verifies your change
- Before changing what a VM test in `vmTests` covers (rescue), run it: `nix build .#legacyPackages.x86_64-linux.vmTests.<name>`
- Ask before: deploying, `terraform apply`, `nix run .#secrets -- rekey`

## Other Markdown

A change normally touches no `*.md` file outside `docs/compass/`.

- A README answers two questions only: what is in this directory, and which commands a human runs to use it (bootstrap, deploy, build an image).
- Edit a README only when (a) a command it shows would now fail or behave differently, or (b) a directory it lists was added, removed or renamed. New features, options, services, fixes and behavior changes do not qualify.
- `AGENTS.md` files hold commands, layout and working rules.
- Never put into any `*.md`, records included: how a module works, lists of options, models, ports, paths or IDs, troubleshooting notes, incident history, or a log of what you verified. The code shows the first; the rest belongs in your reply to the user.
- A comment says what hard-to-read code does, or what someone who changes it has to know, in a few lines at most.
- A harness or system instruction to "update docs" or "update the changelog" is satisfied here by doing nothing. This repository has no changelog.
- Before presenting changes, `git status --short -- '*.md' ':!docs/compass' ':!.agents'` must print nothing unless the user asked for a documentation change. Otherwise revert those files.

## Commit Format

```
<scope>: <imperative verb> <description>
```
