# 2026-12-06: windows on top of each other in the overview

A run between releases, for the row the fan of windows on top of each other adds (#221, PR #232);
the other rows weren't run.

- Date: 2026-12-06
- macOS: 27.2
- Build: the branch `feature/overview-fan-stacked`, from e55d831 to 5222d51, as a development
  `Erwin.app` signed with a self-made identity, at a path new to macOS (a worktree)
- Displays: the built-in display alone
- Skipped contexts: two displays; displays side by side
- How: on the windows in daily use, driven by `erwin` commands; clicks and the trackpad swipes by
  hand; the look judged by eye

| Id | Result | Notes |
|---|---|---|
| OVERVIEW-STACKED | pass | A workspace in the `full` layout and a pile of floating windows fanned out from a little past the card's bottom left corner to as far past its top right, steeper than the card's diagonal, the focused window in front; with still pictures and with outlines, on one line and wrapped; the zoom both ways without a jump; a click on an overshooting part picked the card. Two rounds by eye shaped it: at first the fan stopped short of the card's top (the windows' own space, below the menu bar and inside the gaps), then it overshot only at the top right and ran flatter than the card (6c26065, e55d831). With outlines, the boxes at a fill of 0.14 let the windows behind show through the front one; at 0.55 which one is in front shows (5222d51). |

Found on the way: in the first runs of the worktree's build, a faint edge showed below the menu bar
with the overview closed, and the menu bar's strip stayed sharp while the overview blurred the
rest. It went away with erwind stopped, didn't show with `main`'s build, and didn't come back
with the same branch build started again; it wasn't reproduced. The likeliest cause is the
permissions of a build at a path new to macOS settling, not the branch's code; if it comes back,
`erwin overview show`'s reply and `erwin debug` at that moment are what to keep.
