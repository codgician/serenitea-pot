---
date: 2026-12-27
principles: [values-near-their-cause]
---

# options-only-when-hosts-differ

**Choice.** Modules in this repository exist to share configuration across hosts, not for customizability. A module gets an option only when two hosts set it differently or when it describes the host; everything else is hardcoded into the module. There is no fixed list of allowed options because services differ—this test decides, with `enable` and `package` exempt. A host that needs full customizability bypasses the shared module and uses the upstream nixpkgs or Home Manager module directly.

**Cost & rejected.** The first host that needs another value has to add the option to the module. Passthrough `extraConfig` / `settings` options were rejected.
