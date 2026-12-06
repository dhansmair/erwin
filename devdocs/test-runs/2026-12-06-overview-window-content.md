# 2026-12-06: an overview window's content as one value

A run between releases, for the refactoring of `OverviewWindowLayer`'s content into
`OverviewWindowContent` (#212); only the overview's rows it touches were run.

- Date: 2026-12-06
- macOS: 27.2.1
- Build: 31276c6, the signed debug `Erwin.app` from the branch's worktree, restarted from the
  build of the live-pictures prototype
- Displays: one display
- Skipped contexts: two displays, displays side by side
- How: `erwin overview show` and `hide`, checked with screenshots and `erwin window list`
  before and after; the swipes and Esc by hand

| Id | Result | Notes |
|---|---|---|
| OVERVIEW-SHOW | pass | Every workspace's card with its windows' pictures, the wallpaper blurred behind, the border on the current workspace. Not run: two displays, a parked and a floating window on another display. macOS's dialog for the streams' consent ("requesting to bypass the system private window picker") was open over it, although this build only takes screenshots; whether it was left from the prototype's streams, which ran before the restart, or asked again for screenshots after the rebuild, wasn't told apart. |
| OVERVIEW-CLOSE | pass | `overview hide` and Esc zoomed back into the current workspace, every window in its slot after. Not run: a click beside the cards, `workspace focus` and `window swap` while shown. |
| OVERVIEW-SWIPE | pass | A slow swipe up and down, a short one and a flick, by hand. Not run: a sideways swipe drifting up, the setting off. |
