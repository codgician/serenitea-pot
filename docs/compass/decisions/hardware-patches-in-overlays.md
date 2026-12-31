---
date: 2026-12-29
principles: [upstream-first]
depends: [packages-in-nur]
---

# hardware-patches-in-overlays

**Choice.** A package in `codgician/nur-packages` carries only patches that its upstream could take, each in the form of a commit that can be proposed there. A patch that only our hardware or our way to run the software needs, and that upstream cannot or should not take, is kept in an overlay here. The overlay puts it on the package from nur-packages and gives the result a name of its own, such as `reims-vgpu-cix` for the CIX P1 of sandrone, so that the original stays right for every other machine.

A patch that we have proposed upstream, wherever we keep it, is the same as the proposal, down to its comments. Once upstream has a version with it, we move to that version and delete the patch.

**Cost & rejected.** A review that changes only a comment still means a new build, and for a kernel a restart; such a change may wait for the next update. The binary cache of nur-packages has only the originals, so this repository builds the patched packages. A new version of the original can break a patch here, and nur-packages does not notice. With all patches in nur-packages neither would happen, but others use its packages too, and nobody could tell which patches still have to go upstream.
