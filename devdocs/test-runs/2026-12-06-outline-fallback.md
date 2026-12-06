# 2026-12-06: outlines for pictures that can't be taken

A run between releases, for the step of OVERVIEW-PERMISSION that #219 (PR #223) adds; the other
rows weren't run.

- Date: 2026-12-06
- macOS: 27.2
- Build: the branch `fix/outline-fallback-219` at 4ce709f, as a development `Erwin.app` signed
  with a self-made identity, at a path new to macOS (a worktree)
- Displays: two
- Wallpaper: an aerial, set for all displays
- How: on the windows in daily use, driven by `erwin` commands, Esc by hand; the permission reset
  with `tccutil reset ScreenCapture <bundle id>` under the running erwind, not restarted; checked
  with erwind's log and the look judged by eye

| Id | Result | Notes |
|---|---|---|
| OVERVIEW-PERMISSION (reset under a running erwind) | pass | Before the reset, `overview show` gave pictures. After it, without a restart: every window a box with its app's icon, on the current workspaces and the others, the overview fading in; the reply `overview shown`, erwind still believing it has the permission. The log had `overview windows listing failed - The user declined TCCs for application, window, display capture` at each opening, and macOS brought up its own permission prompt (erwind didn't ask). Before the fix the same reset gave a black overview with no windows (#219). |

Found on the way: the background was macOS's default wallpaper, not the aerial on screen.
`NSWorkspace.desktopImageURL` gives `DefaultDesktop.heic` for an aerial (#225); this touches every
outline view, not only this fallback. That the listing's error says the permission is gone is
#226.
