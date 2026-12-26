---
date: 2026-12-26
principles: [values-near-their-cause]
---

# options-only-when-hosts-differ

**Choice.** A module gets an option only when two hosts set it differently or when it describes the host. Everything else is written into the module, because an option that nobody sets differently only adds maintenance. `enable` and `package` are exempt.

**Cost & rejected.** The first host that needs another value has to add the option to the module.
