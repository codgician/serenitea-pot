---
date: 2026-12-28
---

# hosts-follow-main

**Choice.** Every NixOS host upgrades itself each night to whatever `main` on GitHub holds at that moment, without waiting for CI. This has always been so for the whole flake. nahida, a container whose system is part of paimon's, upgrades with paimon and not by itself. Pushing to `main` therefore deploys to all of them. The macOS hosts are deployed by hand.

**Cost & rejected.** A commit that builds but breaks something reaches every host in the same night. One that does not build leaves the hosts on the system they have until `main` is fixed. A gate, such as a branch that moves only after CI has passed, was considered and not added.
