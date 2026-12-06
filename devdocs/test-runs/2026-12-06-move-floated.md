# 2026-12-06: sending a floated window to another workspace

A run between releases, for `window move-to-workspace` on a floated window only (#128); the other
rows weren't run.

- Date: 2026-12-06
- macOS: 26.6.2
- Build: 82b30a6, a bare debug `erwind` started from the branch's worktree, under the terminal's
  permission
- Displays: one display
- Skipped contexts: all but the floated window in WS-SWITCH; DISP-COMMANDS needs a second
  display, which wasn't connected
- How: two TextEdit documents opened with `open` on a `tall` workspace holding two Ghostty
  windows, one of them floated; driven by `erwin` commands; checked with `erwin window list` (the
  workspace, the frame, the `focused` and `floated` flags) and `devtools/live-check stacking`

| Id | Result | Notes |
|---|---|---|
| WS-SWITCH | pass (floated window only) | Floated, the document was at 617,294. `window move-to-workspace next`: it went to workspace 3, still floated, parked at the right edge at its own height and size; workspace 2 stayed on screen with its tiled windows in their slots, and the focus stayed there. `workspace focus 3`: it came back to 617,294, focused, and workspace 2's windows parked. `window move-to-workspace 2 --follow`: the view went to workspace 2, the document at 617,294, focused and floated, and the tiled windows back in their slots. `window move-to-workspace 1`: it parked, still floated, beside workspace 1. The display was resized during the `workspace focus 1` that followed, so where the document ended there doesn't count; it was on screen, floated and focused, and the tiled window filled the new display. Not run: a floated window moved by hand before it is sent, a strip size kept through the move, a display beside another. |
| DISP-COMMANDS | not run | One display. |
