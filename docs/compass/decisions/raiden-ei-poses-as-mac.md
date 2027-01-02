---
date: 2026-12-29
depends: [packages-in-nur]
---

# raiden-ei-poses-as-mac

**Choice.** raiden-ei hides from Apple's account services that it is a virtual machine, so that it can sign in to an Apple Account. The drivers of its GPU do that for every arm64 guest, as upstream makes them. The services ask a virtual machine for an identity that the Secure Enclave of its host Mac has signed, and sandrone has none. It also reports to be a Mac mini with an M1, because Apple's server refuses to register Messages, which BlueBubbles needs, for the model of a virtual machine. Its serial numbers and the addresses that its firmware reports are kept in one secret, `raiden-ei-identity`, and never change, so that Apple sees the same machine at every start. The address of its network card is not one of them: it is the one of the earlier raiden-ei on paimon, so that the router gives it the same IP address.

**Cost & rejected.** Until its upstream takes it, our patch that lets the firmware name another model has to be ported to every new version, and Apple can start to refuse this machine at any time. A patch of ours that had the firmware send the kernel's question for a virtual machine to the drivers was dropped, because upstream's drivers need no help from the firmware. A plain virtual machine needs none of this, but cannot sign in. One that only hides what it is can sign in, but not use Messages.

**Reopen if.** Apple no longer accepts the sign-in, or macOS lets a guest sign in without the host's Secure Enclave.
