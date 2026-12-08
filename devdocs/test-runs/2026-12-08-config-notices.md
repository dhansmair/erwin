# 2026-12-08: notices for a config file that can't be read

A run between releases, for the row that the first increment of failure notices (PR #251) adds;
the other rows weren't run.

- Date: 2026-12-08
- macOS: 27.2
- Build: the branch `feature/notifications-config`, as a development `Erwin.app` signed with a
  self-made identity, at a path new to macOS (a worktree)
- Displays: one
- How: `erwin config reload` and `erwin restart` from a terminal on a config file broken with an
  unknown key at its top; checked with erwind's log, screenshots and by hand (the prompt, the click)

| Id | Result | Notes |
|---|---|---|
| NOTIFY-CONFIG | pass | The first reload showed macOS's prompt for "Erwin (development)" notifications. Closed with its ×, it left them off: the notice at the next `erwin restart` failed with `Notifications are not allowed for this application` (logged as a failure then, as a skip since). Turned on in System Settings, a reload with another unknown key showed the banner *erwin / Config not loaded / ~/.config/erwin/erwin.toml: unknown setting '…'. The current settings stay.*, with a blank icon (the development app has none); a click on it opened the config file in the editor. The file restored and reloaded withdrew the notice. |

Not run: the start-up notice once notifications were allowed (the restart came before), the
installed `Erwin.app` with its icon, a bare `erwind` (`notice skipped`).
