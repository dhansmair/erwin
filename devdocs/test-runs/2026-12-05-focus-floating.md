# 2026-12-05: focus through floated windows

A run between releases, for the focus walk through floated windows only (#129); the other rows
weren't run.

- Date: 2026-12-05
- macOS: 26.6.2
- Build: 32bb4a4, a bare debug `erwind` started from the branch's worktree, under the terminal's
  permission
- Displays: one display
- Skipped contexts: all but the TALL-FOCUS-FLOAT row
- How: on a `tall` workspace with a Terminal and a Ghostty window, a minimized Safari window
  restored between them and floated, moved by AppleScript so it lay across the Ghostty window;
  driven by `erwin` commands and AppleScript; checked with `erwin window list` (the focused flag)
  and `devtools/live-check stacking` (the frontmost window)

| Id | Result | Notes |
|---|---|---|
| TALL-FOCUS-FLOAT | pass | `master`, then `next` three times: Terminal, Safari, Ghostty, Terminal; `prev` three times went back the same way. Each time Safari got the focus it was the frontmost window, over the Ghostty window that had covered it. Safari hidden (System Events): `next` went Terminal, Ghostty, Terminal. `config set focus.floating skip`: `next`, `next`, `prev` went Ghostty, Terminal, Ghostty. `layout set float`: `next` reached all three in list order, Safari included; back in `tall` only Safari floated and the two others took their slots. `swap next` and `prev` on the Terminal traded places with the Ghostty window, not Safari. A Ghostty tab group of two, floated after the tiled Terminal and Ghostty windows: `next` reached the group; `prev-tab` showed its first tab, and again moved on to the tiled Ghostty window; `next-tab` from there entered the group on its first tab, then showed the second. With `skip`, `prev-tab` and `next-tab` still stepped the floated group's tabs, and `next` from it went to the window after the last tiled one focused. With `focus.tabs = "within"`, `next` walked Terminal, Ghostty, both tabs of the floated group, Terminal. Not run: a display beside another. |
