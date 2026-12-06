# 2026-12-06: the overview's pictures from a source of their own

A run between releases, for taking the getting of pictures out of `MacOverviewPresenter` into
`OverviewPictureSource` (#214); only the overview's rows it touches were run.

- Date: 2026-12-06
- macOS: 27.2.1
- Build: 4bce349, the signed debug `Erwin.app` from the branch's worktree, restarted from
  `main`'s build
- Displays: one display
- Skipped contexts: two displays, displays side by side
- How: `erwin overview show`, `workspace focus next` and `prev` while shown, and `hide`,
  checked with screenshots and `erwin window list` before and after; the swipes and Esc by hand

| Id | Result | Notes |
|---|---|---|
| OVERVIEW-SHOW | pass | Every workspace's card with its windows' pictures, the other workspaces' (handed over late, through the source) included; the border on the current workspace. macOS's dialog for the streams' consent ("requesting to bypass the system private window picker") was open over it again, with `main`'s build, which never streams, running before: screenshots bring it up for a build at a new path. Not run: two displays, a parked and a floating window on another display. |
| OVERVIEW-CLOSE | pass | `workspace focus next` while shown moved the border, every picture unchanged and none grey; `prev` back, then `overview hide` and Esc zoomed into the current workspace, every window in its slot after. Not run: a click beside the cards, `window swap`. |
| OVERVIEW-SWIPE | pass | A slow swipe up and down, a short one and a flick, by hand. Not run: a sideways swipe drifting up, the setting off. |
