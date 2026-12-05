# 2026-12-05: the stack layouts

A run between releases, for the stack row only (#181); the other rows weren't run.

- Date: 2026-12-05
- macOS: 27.2.1
- Build: eb432b2, as a development `Erwin.app` signed with a self-made identity
- Displays: the built-in display only
- Skipped contexts: all but the stack row
- How: on an empty workspace beside the windows in daily use, with throwaway TextEdit and Safari windows and a second Ghostty process, `gaps.inner = 6`; driven by `erwin` commands, AppleScript and mouse drags posted at the HID tap; checked with `erwin window list --json`

| Id | Result | Notes |
|---|---|---|
| LAYOUT-STACK | pass | hstack, three windows: three 592 pt columns, each app in its slot. Four windows with Safari: columns of 443 pt, but Safari keeps its minimum width of 574 pt and runs 126 pt past the display's right edge (five windows: 353 pt slots, Safari overlapping its neighbour); `window list` shows the width it kept, as the row expects, but see the column cap question in #181. Dragging the edge between two windows by 100 pt and the gap by 100 pt each moved both neighbours and no other window. A TextEdit window dropped on the first slot took that slot's width and the windows between moved one slot on (Safari's toolbar didn't start a drag where it was pressed: a control, not erwin). vstack: four rows of 262–263 pt, every app in its slot, Ghostty and Safari included; a row edge and a gap each moved both neighbours only (one row's top settled by 1 pt, rounding); a drop on the first row moved the others down. Back in hstack its widths were its own, untouched by the vstack's drags; after `erwin restart` and a retile, both stacks' sizes came back. Not run: the modifier drag and resize, a swipe, a display beside another. |
