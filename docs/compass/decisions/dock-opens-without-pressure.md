---
date: 2026-12-30
principles: [consistent-desktop, upstream-first]
facts: [dash-to-dock-pressure-barrier]
depends: [gnome-desktop]
---

# dock-opens-without-pressure

**Choice.** The dock opens as soon as the pointer touches the bottom edge, without a push or a delay. With one monitor above another, as on odette's desk, pushing held the pointer at the edge between them every time it moved down.

**Cost & rejected.** Where another monitor lies below, the pointer passes through, so the dock of the upper monitor cannot be opened there with the mouse; the rest of its bottom edge and Super+Q still open it. Brushing the bottom edge by accident opens the dock too; a delay against that was rejected so that the dock opens at once. Pushing with a lower threshold was rejected because it still holds the pointer for about 0.3 seconds and opens the dock on each crossing. A dock on the primary monitor only was rejected because the other monitors would lose theirs. Patching the extension to open the dock near a shared edge was put off until this proves too awkward.

**Reopen if.** Dash to Dock can leave out edges shared with another monitor, or opening the dock on the upper monitor proves too awkward in use.
