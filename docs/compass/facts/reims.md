# reims-vgpu

## reims-vgpu-compile-process

QEMU's reims-vgpu GPU compiles large compute kernels in a separate process. libvirt's default seccomp sandbox does not let QEMU start one, and the application in the guest then gets an error instead of its kernel.

- Context: 2026-12-26; reims-vgpu fbc266bd, libvirt 12.8.0
- Evidence: with libvirt's `-sandbox on,…,spawn=deny`, a test kernel failed with `reims-vgpu-compile: Operation not permitted`; with the sandbox off, the process started
