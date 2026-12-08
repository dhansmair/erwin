# 2026-12-08: the tab walk with `--within`

A run between releases, for `window focus next-tab|prev-tab --within` (#248); the other rows
weren't run.

- Date: 2026-12-08
- macOS: 27.2.1
- Build: ea57fe8, the signed development `Erwin.app` built in the branch's worktree, started with
  `erwin restart`
- Displays: two, the laptop's and an external display above it
- Skipped contexts: a Ghostty tab group (both groups were Finder's, so no keys went to running
  terminals), `prev-tab --within all`
- How: two Finder windows made with AppleScript on the laptop's empty workspaces 2 and 3, their
  tabs added with Cmd+T posted by `devtools/live-check key`: three tabs on workspace 2 (the last
  shown), two on workspace 3 (the second shown); driven by `erwin` commands; checked with
  `erwin window list` (workspace, frame, the `focused` flag) and the shown tab with
  `devtools/live-check ax-events` (the window server's on and off windows)

| Id | Result | Notes |
|---|---|---|
| WIN-FOCUS-WITHIN-CROSS | pass (Finder only) | From workspace 2 with its group's last tab shown and focused, `window focus next-tab --within display` slid workspace 3 into view and focused its group's first tab, which became the shown one (it had shown its second); workspace 2's group parked at the right edge. `prev-tab --within display` slid back: workspace 2 on screen, its group showing its last tab with the focus, workspace 3's group parked. From workspace 4, the laptop's last workspace with a window (one window, no tabs), `next-tab --within all` focused the external display, slid it from workspace 6 to workspace 5 and focused its first window. Not run: a Ghostty group, `prev-tab --within all`, a group entered on the other display. |
