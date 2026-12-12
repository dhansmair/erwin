# 2026-12-12: the strip's shrink and grow

A run between releases, for the strip rows that `window shrink` and `window grow` change (#38,
PR #289); the other rows weren't run.

- Date: 2026-12-12
- macOS: 27.2.1
- Build: 2ca85d5, as a development `Erwin.app` signed with a self-made identity
- Displays: the built-in display, an external display above it; all on the built-in one
- Skipped contexts: all but the two rows below
- How: on an empty workspace beside the windows in daily use, with throwaway TextEdit windows and
  System Settings, `gaps.inner = 6`; driven by `erwin` commands and AppleScript; checked with
  `erwin window list --json`

| Id | Result | Notes |
|---|---|---|
| STRIP-SCROLL | pass | Four windows: two 891 pt halves in view, the rest parked at the right edge. `grow` gave a full 1788 pt window, a second `grow` was refused ("already full"); `shrink` walked half, then 2, 3 and 4 windows in the column, 527/526, 349 and 261/260 pt high with 6 pt gaps, and a fifth `shrink` was refused ("at most 4"); `grow` walked back to full, each step as the docs say. A swap between the bottom of a column of two and the next column left the shape as it was, the windows trading places. A new window opened while the top of a column was focused came in as a column of its own after it, the column untouched. `window focus next` to the end and back scrolled the view each time, every window out of view parked. |
| STRIP-COLUMN-MIN | known limitation (#22) | System Settings keeps its minimum height of 470 pt: in a column of two (526 pt slots) it fits; in a column of three (349 pt slots) it reaches 115 pt over the window below, in a column of four (260 pt slots) over the next two. It also keeps its width (740 pt in an 891 pt slot). `window list` shows the frames it kept. The TextEdit windows took their slots exactly. |
