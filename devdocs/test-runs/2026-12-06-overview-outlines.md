# 2026-12-06: outlines in the overview

A run between releases, for the overview's rows that outlines touch (#204, PR #220); the other
rows weren't run.

- Date: 2026-12-06
- macOS: 27.2
- Build: the branch `feature/overview-outlines-204` at 9992894, as a development `Erwin.app`
  signed with a self-made identity, at a path new to macOS (a worktree)
- Displays: the built-in display and an external display above it
- Skipped contexts: displays side by side; a dynamic or aerial wallpaper (a still picture was
  set)
- How: on the windows in daily use, driven by `erwin` commands; Esc, clicks and the trackpad
  swipes by hand (a posted Esc reached the terminal instead, the overview having closed); the
  permission reset with `tccutil reset ScreenCapture` and erwind restarted after each reset;
  checked with erwind's log at info, `live-check stacking` and the look judged by eye

| Id | Result | Notes |
|---|---|---|
| OVERVIEW-SHOW | pass | `"still"` with the permission: pictures, the wallpaper blurred, the current workspaces bordered, the zoom out starting from the display as it was. macOS's second consent ("bypass the system private window picker") came up, as expected for a build at a new path. |
| OVERVIEW-CLOSE | pass | Esc zoomed back into the current workspace; a click on another card switched to it. |
| OVERVIEW-SWIPE | pass | A slow swipe up followed the fingers and settled shown; down closed it. |
| OVERVIEW-OUTLINES | pass | With the permission and without: each window a translucent box with its app's icon, the wallpaper from its file, blurred; no screen recording item. A fade over the whole opening showed the outlines and the real windows through each other for most of a slow swipe, which read as a mismatch; over the first tenth of the opening (3b36e6a) it looked right. |
| OVERVIEW-PERMISSION | pass | Without the permission, `"still"`: `overview show` opened outlines and replied with the note, exit status 0; a swipe up opened outlines. On the first build of the run, macOS's prompt opened under the overview and the window focused as it closed covered it; asked again while it was pending, nothing showed. Since 9992894 erwind asks once the overview has closed and raises the prompt: after Esc and after a swipe down it came up in front with the keys. After a refusal, asking again showed nothing (erwind logged that no prompt came up). With `"outlines"` nothing asked and the reply was `overview shown`. Granted again, erwind restarted: still pictures came back. |

Found on the way: after the permission was reset under a running erwind, `CGPreflightScreenCaptureAccess` still said yes, so the overview took still pictures that came out empty: the black background and no windows (#219).
