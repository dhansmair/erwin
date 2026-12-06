# 2026-12-06: the overview's wallpaper kept by a type of its own

A run between releases, for taking the wallpaper out of `WindowCapture` into `Wallpapers`
(#215); only the overview's rows it touches were run.

- Date: 2026-12-06
- macOS: 27.2.1
- Build: 95a4738, the signed debug `Erwin.app` from the branch's worktree, restarted from the
  previous branch's build
- Displays: one display
- Skipped contexts: two displays, displays side by side
- How: `erwin overview show` and `hide` twice with `log.level` at `debug`, checked with a
  screenshot, the log and `erwin window list` before and after; the swipes and Esc by hand

| Id | Result | Notes |
|---|---|---|
| OVERVIEW-SHOW | pass | Every workspace's card with its windows' pictures over the wallpaper, blurred. The first opening took the wallpaper (0 of 1 kept, 0.17 s to open); the second kept it (1 of 1 kept, 0.09 s). macOS's dialog for the streams' consent came up again, for a build at a new path. Not run: two displays, a parked and a floating window on another display. |
| OVERVIEW-CLOSE | pass | `overview hide` and Esc zoomed into the current workspace, every window in its slot after. Not run: a click beside the cards, `workspace focus` and `window swap` while shown. |
| OVERVIEW-SWIPE | pass | A slow swipe up and down, a short one and a flick, by hand. Not run: a sideways swipe drifting up, the setting off. |
