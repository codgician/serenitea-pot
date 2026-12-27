---
date: 2026-12-26
facts: [apple-account-vm-identity]
depends: [packages-in-nur]
---

# raiden-ei-poses-as-mac

**Choice.** raiden-ei reports to be a Mac mini with an M1, and hides from Apple's account services that it is a virtual machine, so that it can sign in to an Apple Account. Its serial number and the addresses that its firmware reports follow from one secret identifier, and Apple sees the same machine at every start. The address of its network card is not one of them: it is the one of the earlier raiden-ei on paimon, so that the router gives it the same IP address.

**Cost & rejected.** Our patch for the firmware has to be ported to every new version of it, and Apple can start to refuse this machine at any time. A plain virtual machine needs no patch, but cannot sign in.

**Reopen if.** Apple no longer accepts the sign-in, or macOS lets a guest sign in without the host's Secure Enclave.

**Unverified.** That Messages and FaceTime accept the account.
