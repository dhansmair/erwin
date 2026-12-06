# 2026-12-06: live pictures in the overview

A run between releases, for `overview.pictures = "live"` (#216, part of #201); only the
overview's rows it touches were run, OVERVIEW-LIVE in part.

- Date: 2026-12-06
- macOS: 27.2.1
- Build: the signed debug `Erwin.app` from the branch's worktree (da3ebdd, 677129b after the
  review's fixes, 209b5a0 after the modes, 09cbb7b after the second review's: 9 of 9 streams
  started in 0.41 s), restarted from the previous build each time
- Displays: one display
- Skipped contexts: two displays, displays side by side
- How: `config set overview.pictures live` and `still`, `overview show` and `hide`, `workspace
  focus` while shown, checked with screenshots (a card compared between two a second apart), the
  log at `debug`, `live-check stacking` and `erwin window list` before and after; the swipes and
  Esc by hand

| Id | Result | Notes |
|---|---|---|
| OVERVIEW-SHOW | pass | With still and with live pictures. Still started no streams; live started one per window (9 in 0.44 s) once the overview was open, and the screen sharing item showed in the menu bar. macOS's dialog for the second consent came up for the build at a new path. |
| OVERVIEW-CLOSE | pass | `overview hide` and Esc, every window in its slot after; erwind kept running with the streams stopped. |
| OVERVIEW-SWIPE | pass | A slow swipe up and down, a short one and a flick, by hand, with live pictures: the zoom's first and last frames looked like the display, the drawn shadows included. |
| OVERVIEW-LIVE | partly | A card with a terminal printing changed between two screenshots, an idle one didn't. Terminals (Ghostty) on a parked float workspace moved only while no opaque parked window lay above their strips at the parking edge (#217, `macos-behaviour.md`): with the workspace in view, or with the opaque window's (Firefox's) in view. Not run: a video, a pick into the video's workspace. |
