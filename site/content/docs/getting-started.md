---
title: Getting started
weight: 30
---

# Getting started

Once erwin is [installed](installation.md), this page takes you from the first start to your own
keys and settings.

## Start erwin

```bash
erwin start
```

> [!IMPORTANT]
> erwin now runs in the background and keeps running when you close
> the terminal. It will prompt for Accessibility permission: System Settings > Privacy &
> Security > Accessibility lists `Erwin.app`; turn it on.
> erwin tiles your windows once it notices (if it doesn't within a few seconds, run `erwin restart`).

Check the status:
```bash
erwin status
```

## Permissions

erwin needs Accessibility permission. macOS grants it to the app that starts `erwind`, so grant it in System Settings > Privacy & Security > Accessibility to the terminal you run `erwin start` (or `erwind`) in, or to `Erwin.app` when `erwind` runs as an app. Without it, erwin still runs and answers `erwin ping`, and the other commands print what to do. Once you grant the permission, erwin picks it up within a second; you don't have to restart it. It also waits, and says so, while macOS refuses its Accessibility calls although the permission is on (a stale entry; see [Troubleshooting](troubleshooting.md#nothing-is-tiled-or-commands-say-there-is-no-permission)), and while the screen is locked, when macOS shows it no windows.

Run `erwin stop` before you switch off or remove that permission: taking it away while erwin runs can stop all keyboard and mouse input until a forced restart (see [Troubleshooting](troubleshooting.md#nothing-is-tiled-or-commands-say-there-is-no-permission)). If the permission is switched off anyway, erwin stops watching the mouse at once, leaves every window where it is and waits for the permission; once it is back, erwin carries on with its workspaces.

[`erwin overview`](commands.md#overview) needs the Screen Recording permission, for the same app, in System Settings > Privacy & Security > Screen & System Audio Recording, to show pictures of your windows; nothing else does. Without it the overview shows outlines instead, and when the overview closes, macOS asks for the permission, unless `overview.pictures = "outlines"`. macOS then asks once more whether erwin may "bypass the system private window picker and directly access your screen and audio": allow it. It asks again for an `Erwin.app` at another place, such as a build of your own.

## Several displays

Keep **Displays have separate Spaces** on (System Settings > Desktop & Dock), as macOS has it by default. erwin parks the windows of the workspaces you don't see just past an edge of each display, and in the [strip](layouts.md) a column scrolling out lies partly past an edge; with the setting on, macOS shows none of that on the display beside it. With it off, those parts show there.

## Your windows, tiled

As soon as it has the Accessibility permission, erwin tiles the windows on the main display, ordered left to right as they were on screen. Each display has a row of workspaces, four by default, and the menu bar shows them as
numbers, such as `1 [2] 3 4`, and as a small map of their windows. A workspace starts with the
`tall` layout: the first window of its list, the master, on the left, the others stacked on the
right. [Concepts](concepts.md) explains the terms, and [Layouts](layouts.md) the other layouts.

## Try a few commands

```bash
erwin window focus next       # focus the next window of the list
erwin window swap master      # swap the focused window with the master
erwin layout next             # go through tall, grid and full
erwin workspace focus 2       # slide to workspace 2
erwin overview toggle         # zoom out to every workspace, and pick one
erwin window move-to-workspace 1 --follow   # take the focused window to workspace 1
```

With a trackpad, swipe sideways with three fingers to move between workspaces. With the mouse,
drag the gap between two windows to resize them, or hold Option and drag anywhere in a window to
move it. [Features](features.md) has the rest, and the [command reference](commands.md) every
command.

## Bind keys

erwin has no hotkeys of its own: you bind keys to `erwin` commands with a tool such as
[skhd](https://github.com/koekeishiya/skhd), Karabiner-Elements or Raycast. With skhd, for example:

```
cmd - j : erwin window focus next
cmd - k : erwin window focus prev
cmd - 1 : erwin workspace focus 1
cmd + shift - 1 : erwin window move-to-workspace 1 --follow
```

[Keybindings](keybindings.md) has a full suggested set for all three tools.

## Change a setting

```bash
erwin config                  # open ~/.config/erwin/erwin.toml; a save applies it
erwin config set gaps.inner 8 # or try a setting until erwin stops
```

The file starts with every setting at its default and a comment each; [Configuration](configuration.md)
explains them.

## Stop or restart

```bash
erwin restart   # after an update; every window stays where it is
erwin stop      # every window goes back where it was before erwin
```

[start, stop, restart](commands.md#start-stop-restart) explains what each does in full.
