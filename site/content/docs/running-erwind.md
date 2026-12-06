---
title: Running erwind
weight: 20
---

# Running erwind

```bash
erwin start    # start erwind in the background
erwin status   # is it running, and which build?
erwin restart  # after rebuilding or installing a new version; windows stay put
erwin stop
```

`erwin start` runs the `erwind` that sits in the same folder as `erwin` (after following symlinks), detached from the terminal: closing the terminal doesn't stop it. Its output goes to `~/.erwin/erwin.log`, which starts empty on every start; the previous run's log is kept as `~/.erwin/erwin.log.1`. `erwin start` waits until `erwind` answers, at most 10 seconds, and shows the end of the log if `erwind` exits right away. It then checks that `erwind` can reach your windows (see `access` under [status](commands.md#status)), waiting up to 4 seconds for apps that haven't answered yet, and fails with the reason and the fix if it can't. `erwind` keeps running then.

You can also run `erwind` yourself in a terminal, which keeps its output there; that's handy for debugging.

**As an app.** If a `Erwin.app` sits in the same folder as `erwin` (Homebrew and `make install` put it there, see the README), `erwin start` launches it instead, through macOS, without taking the focus. An installed one runs from a copy in `~/Applications`, where Spotlight finds it: `erwin start` and `restart` copy it there when the copy is missing or another build, and say so; `erwin status` warns when a new build waits next to `erwin`. You can also start `erwind` by opening Erwin from Spotlight. A development build (`make build`) runs where it was built. `erwind` then runs as an app of its own and needs the permission for `Erwin.app`, not for the terminal, and `erwind` opens `~/.erwin/erwin.log` itself. `erwin start` hands it `ERWIN_SOCKET`, `ERWIN_CONFIG`, `PATH`, `EDITOR` and `VISUAL`, which macOS wouldn't pass on. If the `erwind` inside `Erwin.app` is older than the one beside it (after a plain `swift build`), `start` refuses and says how to rebuild it. An app signed ad hoc (built without `SIGN_ID`) is a new app to macOS with every build: its entry in System Settings stays on but no longer works. `erwin restart` onto a new build of it puts every window back where it was, hands the workspaces over, removes the old entry once the old `erwind` has quit, and starts the new one, which asks for the permission; once you turn it on, the windows go back to their workspaces.

`erwind` needs Accessibility permission. macOS grants it to the app that starts `erwind`, so grant it in System Settings > Privacy & Security > Accessibility to the terminal you run `erwin start` (or `erwind`) in, or to `Erwin.app` when `erwind` runs as an app. Without it, `erwind` still runs and answers `erwin ping`, and the other commands print what to do. Once you grant the permission, `erwind` picks it up within a second; you don't have to restart it. It also waits, and says so, while macOS refuses its Accessibility calls although the permission is on (a stale entry; see [Troubleshooting](https://github.com/dhansmair/erwin/blob/main/docs/troubleshooting.md#nothing-is-tiled-or-commands-say-there-is-no-permission)), and while the screen is locked, when macOS shows it no windows.

Run `erwin stop` before you switch off or remove that permission: taking it away while `erwind` runs can stop all keyboard and mouse input until a forced restart (see [Troubleshooting](https://github.com/dhansmair/erwin/blob/main/docs/troubleshooting.md#nothing-is-tiled-or-commands-say-there-is-no-permission)). If the permission is switched off anyway, `erwind` stops watching the mouse at once, leaves every window where it is and waits for the permission; once it is back, `erwind` carries on with its workspaces.

[`erwin overview`](commands.md#overview) needs the Screen Recording permission, for the same app, in System Settings > Privacy & Security > Screen & System Audio Recording, to show pictures of your windows; nothing else does. Without it the overview shows outlines instead, and when the overview closes, macOS asks for the permission, unless `overview.pictures = "outlines"`. macOS then asks once more whether erwind may "bypass the system private window picker and directly access your screen and audio": allow it. It asks again for an `Erwin.app` at another place, such as a build of your own.

As soon as it has the Accessibility permission, `erwind` tiles the windows on the main display, ordered left to right as they were on screen.

**Stopping.** `erwin stop`, Ctrl-C in the terminal running `erwind`, or SIGTERM (`pkill erwind`) all stop it cleanly: `erwind` puts every window it moved back where it was, parked windows included. A crash or `kill -9` skips this step, and windows of other workspaces stay parked at the edge of the display. Run `erwin start` to get them back: it tiles every window it finds, parked ones included, and a later `erwin stop` leaves them in view.

**Restarting** with `erwin restart` is different: the old `erwind` leaves every window where it is and writes its workspaces (windows, order, focus, layouts, floated windows) to `~/.erwin/erwin.state.json`. The new `erwind` carries on from that file and deletes it, so nothing moves and every window stays on its workspace. Windows closed in between are left out; windows opened in between join the current workspace, or their app's assigned workspace.

**After a rebuild** the running `erwind` is still the old version, and a newer `erwin` may send it commands it doesn't know (`unknown request: erwind is probably older than erwin`). `erwin status` warns when the `erwind` binary has changed since it started. Run `erwin restart`.

Only one `erwind` can run per socket. Starting a second one fails with `already running`.
