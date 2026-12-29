# Apple account services

## apple-account-vm-identity

Apple's account services ask a macOS guest for an identity that the Secure Enclave of the host Mac signs. On another host there is none, and signing in to an Apple Account fails. The services learn that they run in a guest from `kern.hv_vmm_present` and the machine's model.

- Context: 2026-12-26; arm64 macOS 27.3.1 on sandrone
- Evidence: an Apple Account signed in on raiden-ei only after the model was another and the sysctl was hidden from `adid`, `akd`, `apsd`, `avconferenced`, `callservicesd`, `fairplayd`, `fairplaydeviceidentityd`, `identityservicesd` and `imagent`
