# 2026-12-13: notices for commands that failed from a hotkey

A run between releases, for the row that the second increment of failure notices (PR #315) adds;
the other rows weren't run.

- Date: 2026-12-13
- macOS: 27.2
- Build: the branch `feature/notifications-commands`, as a development `Erwin.app` signed with a
  self-made identity, with notifications allowed
- Displays: two
- How: `erwin` commands with their error output sent to a file or `/dev/null`, as a hotkey tool
  runs them, and under `script` for a real terminal; erwind not running stood in for by
  `ERWIN_SOCKET` naming a socket nothing listens on, which takes the same path without putting
  the windows back; checked with erwind's log at `info`, screenshots and a click by hand

| Id | Result | Notes |
|---|---|---|
| NOTIFY-COMMAND | pass | A workspace that doesn't exist, twice: one banner *erwin / Command failed: erwin workspace focus 9 / workspace 9 does not exist (…)*, and a `command failed` line in the log for each run. A display that doesn't exist, twice: `notice posting - command` once. `window swap next` with one window on the workspace: exit status 1, no notice, no log line. A failing command under `script`: the error printed, nothing logged or posted. With no erwind: *erwin / erwind isn't running / erwin window focus next needs it. Start it with erwin start.*, shown with Script Editor's icon; run again at once, nothing (the stamp file unchanged). `window list` and `status` with no erwind: nothing posted, no stamp written. A click on a command notice opened the log in Console, following it. |

Not run: a real hotkey tool (skhd, Karabiner, Raycast), a failing `erwin start`, a bare `erwind`
answering that it can't post.

Found on the way: a command `erwin` can't parse (status 2) fails before anything is sent, so a
typo in a hotkey binding isn't posted.
