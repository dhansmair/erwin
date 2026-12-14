---
title: Troubleshooting
weight: 90
---

# Troubleshooting

When something goes wrong, two commands put things right:

- `erwin tiling off` stops erwin from moving windows and brings every parked window back.
- `erwin stop` stops erwin and puts every window it moved back where it was.

## Where to look

- `erwin status` says whether erwin runs, which binary and config it uses, and whether tiling is
  on or waiting for permission.
- `erwin window list` shows every window erwin knows, with its workspace, slot and frame.
- `erwin debug at` shows what erwin sees and decides at the pointer, and `erwin debug windows`
  where its picture of the windows differs from macOS's (see the
  [command reference](commands.md#debug-at)).
- `~/.erwin/erwin.log` holds what erwin printed since `erwin start`, and its log at
  `log.level`: warnings and errors unless you change it. The run before, up to the last `erwin
  start` or `restart`, is in `~/.erwin/erwin.log.1`. For more while you look into
  something, run `erwin logs --level info` (or `debug`), reproduce the problem, and watch the
  lines arrive. `grep pointer ~/.erwin/erwin.log` searches the whole file.
  Each line has the date and time, the level, a category (`ax`, `manager`, `pointer`, `ipc`,
  `indicator`, `erwind`) and what happened, such as `window focusing - #7349 (Firefox)`: a window by its number and app, never its title. `erwin restart`, `config reload` or a save of the config file puts the level back.
- `log stream --predicate 'subsystem == "erwin"'` shows the same lines and more in the unified log
  (it may need an administrator).

## Nothing is tiled, or commands say there is no permission

erwin needs Accessibility permission, and macOS gives it to the app that started `erwind`: the
terminal you ran `erwin start` in. Open System Settings > Privacy & Security > Accessibility and
turn that terminal on (add it with `+` if it isn't listed). erwin notices within a second; no
restart needed. If you start `erwind` from another terminal app later, that one needs the
permission too. When `erwind` runs as an app (`erwin status` shows a `binary` inside
`Erwin.app`), the permission belongs to `Erwin.app` instead, whichever terminal you use; `erwin
start` makes macOS ask for it. If erwin doesn't notice within a few seconds, run `erwin
restart`.

If the terminal is listed and on but nothing happens, macOS may have kept a stale entry (after an
app updates, or after restarting the Mac or logging in again). `erwin start` and `erwin status`
then say `Accessibility calls refused although the permission is on` or `sees none of the windows
on screen`. Run `erwin stop` first, then remove the terminal with `−`, add it again, and run
`erwin start`. For `Erwin.app`, remove it with `−` and run `erwin start`, which asks again.

If `erwin status` says `waiting for the screen to be unlocked`, nothing is wrong: macOS shows no
windows while the screen is locked, and erwin starts once it is unlocked.

**Always stop erwin before you switch off or remove its Accessibility permission** (its
terminal's, or `Erwin.app`'s).
macOS can stop all keyboard and mouse input when that permission is taken away from a process
watching the mouse buttons, as erwin does. The pointer still moves, but nothing can be clicked
or typed, and only a forced restart (holding the power button) gets out of it.

## The workspaces didn't come back

erwin carries its workspaces from one start to the next in `~/.erwin/erwin.state.json`, which it writes as it runs and as it stops. After the Mac restarts, windows are found again by their app (see [limitations](limitations.md)). The log says what happened at the start: `state found` when it read the file (with a note when it is from before the Mac restarted), `state matching` how many windows of a file from before the Mac restarted it found by their app, `state restoring - … windows taken over` when it put them back, and `state reading failed` with the reason when it didn't. A start after one that stopped while putting them back drops the file (`state dropped`), and a notification says so.

## `erwind is not running`

Run `erwin start`. If it exits right away, it prints the end of `~/.erwin/erwin.log`, which says
why. A broken config file doesn't stop it: erwin logs the error and starts with the defaults.

## A window is gone

It is most likely parked: moved just past the edge of its display, with a one-point column showing.

- `erwin window list` shows its workspace; `erwin workspace focus <n>` brings it into view. Cmd-Tab
  to its app also switches there.
- If `erwind` crashed or was killed with `kill -9`, windows of other workspaces stay parked. Run
  `erwin start`: each window comes back to its workspace, and one erwin didn't know is tiled on
  the current one. An `erwin stop` afterwards leaves them all in view.
- `erwin tiling off` brings every parked window back at once.

## A window isn't tiled

- Dialogs, sheets and panels are never tiled, nor are windows that can't be resized and have no
  full screen button (a reminder popup, Calculator), nor windows you floated with `erwin window
  float toggle` (`window list` shows them as `dialog`, `float`, `other` or `floated`).
- Windows of apps without a Dock icon (menu bar apps) aren't tracked.
- Windows in native fullscreen, and windows on another macOS Space, are left alone. erwin works
  best with one Space per display: its workspaces replace Spaces.
- A window that appeared while the app was busy may only be picked up once you focus it.

## A window doesn't fill its slot

Some apps have a minimum size (System Settings, for example), and terminals size their windows in
whole character cells. macOS then keeps the window a little larger or smaller than its slot.

## A swipe also switches Spaces, goes back a page or opens Mission Control

macOS's own swipes still work alongside erwin's. In System Settings > Trackpad > More Gestures, set
*Swipe between full-screen applications*, *Mission Control* and *App Exposé* to four fingers (or
off), and make sure *Swipe between pages* doesn't use three fingers. Or give erwin four fingers
(`gestures.workspaces = "swipe-4"`, the same for `gestures.scroll` and `gestures.overview`) and
keep macOS on three. See [Swiping between workspaces](features.md#swiping-between-workspaces)
and [Overview of the workspaces](features.md#overview-of-the-workspaces).

## Swipes, focus follows mouse or Option-drag do nothing

`erwin status` lists what erwin listens for on the `input` line. A feature missing from it is
off in the config; `(refused by macOS)` after it means macOS wouldn't let erwin listen, usually
for want of the Accessibility permission. macOS also turns a listener off when erwin is slow to
answer it, for instance just after waking from sleep. erwin checks every 2 seconds and turns it
back on, and `erwin status` says how often that happened. If a feature still does nothing, run
`erwin restart`.

## Option-drag doesn't work in an app any more

While `mouse.modifier` is `"option"` (the default), Option-drag anywhere in a window moves it, so
Finder's Option-drag copy and block selection in terminals don't reach the app. Set
`mouse.modifier = "none"` (or another combination, such as `"ctrl+option"`) and save the file.
Option-click still reaches the app.

## `unknown request: erwind is probably older than erwin`

You updated `erwin` but `erwind` still runs the old version. Run `erwin restart`; windows stay where
they are.

## A workspace comes into view on its own

Focus moved to a window on that workspace: an app focused one of its windows (as some do when a
window opens), or focus follows mouse moved the focus to an app. With `log.level` at
`info`, the log says which window: `workspace switching - 2 on display 1 - focus moved to #7349
(Firefox)`. At `debug` it also has a `window focused` line for each focus erwin reads.

## Windows move on their own after plugging in a display

macOS moves windows when displays change, and erwin places every window again about a second after
macOS is done. If something still looks wrong, `erwin workspace retile` puts the current workspace's
windows back into their slots.

## The map or the workspace numbers are missing from the menu bar

On a Mac with a notch, macOS hides menu bar items that don't fit beside it, without saying so.
erwin's items are among them when the menu bar is full: turn off an item you don't need
(`indicators.text.enabled` or `indicators.map.enabled`, or another app's), or hold Command and
drag erwin's item further right.

## Notifications

When the config file can't be read, at the start, on a save or on `erwin config reload`, erwin posts a macOS notification that says why, so the error doesn't go unseen when the command ran from a hotkey. Clicking it opens the config file. The same error within 10 seconds isn't posted again; another error is. Once the file is read again, the notification goes away.

A command that fails from a hotkey (skhd, Karabiner, Raycast) is posted too, such as *Command failed: erwin workspace focus 9* with why; clicking it opens the log. A command that had nothing to act on, such as `window focus next` on an empty workspace, isn't: it does nothing, as it should. Commands that only ask, such as `erwin window list` or `erwin status`, are never posted: scripts run them, and a status bar may run them every second. In a terminal, the error printed there is enough, and nothing is posted. When erwin isn't running, or can't post (a bare `erwind`), the command posts the notice itself, such as *erwind isn't running*; macOS shows those as Script Editor's, the same one isn't posted again within 10 seconds, and they come whatever `notifications.enabled` says.

Each start also says what it took over, such as "Restored 4 workspaces, 11 windows (2 matched by app, 1 waiting)", or "Started afresh: no saved arrangement"; carrying on once the Accessibility permission is back, erwin only writes it to the log. "Waiting" windows are ones that weren't there yet at the start: an app that answers slowly, the windows behind a locked screen, or after the Mac restarted, a window its app hasn't opened again yet. erwin gives each its workspace when it appears; after a restart of the Mac, only within 3 minutes of the start.

erwin posts them only when it runs as `Erwin.app`: a bare `erwind` in a terminal writes the error to its log and terminal instead. macOS asks for the permission at the first one, as a notification of its own: choose Allow there. Closing it with its × counts as Don't Allow, and macOS doesn't ask again; turn them on, or change how they show, in System Settings > Notifications > Erwin. To turn them off in erwin, set `notifications.enabled = false`; a file erwin can't read can't turn them off, so its error is posted all the same.

## `erwin overview` shows outlines, or asks for the Screen Recording permission

The overview shows pictures of your windows, which macOS allows only with the Screen Recording permission; without it, it shows each window as an outline with its app's icon, and asks for the permission. For pictures, turn it on in System Settings > Privacy & Security > Screen & System Audio Recording for the app that has erwin's Accessibility permission: `Erwin.app`, or the terminal that runs `erwind` (see [Permissions](getting-started.md#permissions)), then run the command again. macOS may ask to quit and reopen that app first; for `Erwin.app`, `erwin restart` does it. Nothing else in erwin needs the permission. To keep the outlines and stop being asked, set `overview.pictures = "outlines"`.

If the overview shows outlines without asking, and the permission was turned off or reset while erwin ran, run `erwin restart`: macOS keeps telling a running erwin it has the permission, but gives it no pictures.

## Workspaces slide the windows though `slides.mode` is `"pictures"`

Pictures need the Screen Recording permission. The first switch asks for it, and erwin posts a notice to restart it: turn the permission on in System Settings > Privacy & Security > Screen & System Audio Recording for the app that has erwin's Accessibility permission (`Erwin.app`, or the terminal that runs `erwind`), then run `erwin restart`, as macOS tells a running program of the grant only once it restarts. Until then, and for a switch whose pictures can't be taken, the windows slide themselves; `window move-to-workspace --follow` always does. At `log.level` `debug`, each slide or swipe with pictures logs its steps as `slide pictures …`, and `picture slide fell back` or `picture swipe fell back` says the pictures couldn't be taken.

## Slides, swipes or resizes are jerky

At `log.level` `info`, every slide, swipe and drag that moved windows leaves one line on what it
cost:

```
slide finished - 23 frames (longest gap 56.0 ms), 46 writes in 93.6 ms, slowest 47.1 ms #3993 (Microsoft Edge), 45 updates
```

A slide has at most 31 frames, 8 ms apart. Fewer frames and long gaps mean the windows' apps were
slow to move them, and the slowest write names the window that held it up most. Include these
lines when you report it.

## Reporting a bug

See [CONTRIBUTING.md](https://github.com/dhansmair/erwin/blob/main/CONTRIBUTING.md#reporting-a-bug) for what to include. The
[open issues](https://github.com/dhansmair/erwin/issues) and erwin's [limitations](limitations.md)
may already describe it.
