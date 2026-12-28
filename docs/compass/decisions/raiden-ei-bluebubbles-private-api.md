---
date: 2026-12-28
principles: [values-near-their-cause]
facts: [bluebubbles-private-api-injection]
depends: [raiden-ei-always-on]
---

# raiden-ei-bluebubbles-private-api

**Choice.** raiden-ei gives up library validation and System Integrity Protection, so that BlueBubbles can use its Private API. Its configuration turns off library validation; System Integrity Protection is disabled by hand from Recovery. No other Mac does either.

**Cost & rejected.** Both protections are gone for the whole machine, which is signed in to an Apple Account and always reachable. Without the Private API BlueBubbles needs neither change, but it only sends and receives ordinary messages. Taking the setting out of the configuration does not restore library validation: the preference has to be set to false or deleted.

**Reopen if.** BlueBubbles leaves raiden-ei, or its Private API works with either protection turned on.

**Unverified.** That this virtual machine can disable System Integrity Protection from its Recovery, that it still starts and stays signed in afterwards, and that the helper loads on macOS 27.
