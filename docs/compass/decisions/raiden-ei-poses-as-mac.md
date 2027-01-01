---
date: 2026-12-29
depends: [packages-in-nur]
---

# raiden-ei-poses-as-mac

**Choice.** raiden-ei reports to be a Mac mini with an M1, and hides from Apple's account services that it is a virtual machine, so that it can sign in to an Apple Account. They ask a virtual machine for an identity that the Secure Enclave of its host Mac has signed, and sandrone has none. Its serial numbers and the addresses that its firmware reports are kept in one secret, `raiden-ei-identity`, and never change, so that Apple sees the same machine at every start. The address of its network card is not one of them: it is the one of the earlier raiden-ei on paimon, so that the router gives it the same IP address.

**Cost & rejected.** Until their upstreams take them, our patches for the firmware and for the drivers of the GPU have to be ported to every new version, and Apple can start to refuse this machine at any time. A kernel extension such as VMHide would need no patch of ours, but it is for Intel Macs, and an arm64 kernel lets no extension change it. A plain virtual machine needs none of this, but cannot sign in.

**Reopen if.** Apple no longer accepts the sign-in, or macOS lets a guest sign in without the host's Secure Enclave.

**Unverified.** That Messages and FaceTime accept the account.
