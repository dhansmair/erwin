---
title: Command reference
weight: 70
---

# Command reference

```
erwin <command> [arguments]
erwin <window|workspace|layout|display|config|debug> <command> [arguments]
erwin --version
```

Commands are grouped by what they act on: `erwin window focus next` focuses a window, `erwin workspace focus next` a workspace, `erwin config set` a setting. The commands about erwin itself, and `tiling`, stand alone. `erwin window` (or `workspace`, `layout`, `display`, `config`, `debug`) on its own lists the commands it has. The `debug` commands are for finding problems, and their output may change in any release.

`erwin --version` prints the version of `erwin`, such as `erwin 0.1.0`; `erwin status` also shows the version of the running `erwind`.

A command that fails prints why and exits with status 1. Run from a hotkey, where nothing shows what it prints, erwin also posts the error as a [notification](troubleshooting.md#notifications); a command that had nothing to act on, such as `window focus next` on an empty workspace or `window swap next` with one window, exits with status 1 but isn't posted.

| Command | What it does |
| --- | --- |
| `start` | Start erwin in the background |
| `stop` | Stop erwin; windows go back where they were |
| `restart` | Stop erwin and start it again, keeping the windows in place |
| `status` | Show whether erwin is running, and which build |
| `ping` | Check that erwin is running |
| `tiling on\|off\|toggle` | Start or stop tiling |
| `window list [--json]` | Show the windows erwin is tracking |
| `window focus next\|prev\|master\|left\|right\|next-tab\|prev-tab [--within workspace\|display\|all]` | Move focus along the workspace's list, to a side, or to another tab |
| `window swap next\|prev\|master` | Swap the focused window with another one |
| `window move left\|right` | Move the focused window to the left or right |
| `window promote` | Move the focused window into the master section of `tall` |
| `window demote` | Move the focused window out of the master section of `tall` |
| `window float on\|off\|toggle` | Float the focused window, or tile it again |
| `window close` | Close the focused window |
| `window shrink` | Bring one more window to the focused one, in `strip` and `pages` |
| `window grow` | Make room around the focused window, in `strip` and `pages` |
| `window move-to-workspace prev\|next\|<n> [--follow] [--within display\|all]` | Send the focused window to another workspace |
| `window move-to-display prev\|next\|<n> [--follow]` | Send the focused window to another display |
| `workspace focus prev\|next\|<n> [--within display\|all]` | Switch to another workspace |
| `workspace move-to-display prev\|next\|<n>` | Move the current workspace to another display |
| `workspace retile` | Put every tiled window back into its slot |
| `layout set tall\|grid\|full\|hstack\|vstack\|strip\|pages\|float` | Choose the layout |
| `layout next` | Switch to the next layout of `layouts.cycle` |
| `layout ratio +<step>\|-<step>` | Widen or narrow the master column |
| `display focus prev\|next\|<n>` | Focus another display |
| `logs [--level debug\|info\|warning\|error]` | Show erwin's log and follow it |
| `config get [<setting>]` | Show a setting, or every setting |
| `config set <setting> <value>` | Change a setting until erwin stops or the config is reloaded |
| `config reload` | Read the config file again and apply it |
| `config edit` | Open the config file in your editor |
| `debug at [<x> <y>] [--json]` | Show what erwin sees and does at a point on screen |
| `debug windows [--json]` | Show where erwin's picture of the windows differs from what macOS reports |

Commands that change windows act on the current workspace. All of them except `start`, `stop`, `restart`, `status`, `logs`, `ping`, `tiling`, `window list`, `window close` and the `config` commands need tiling to be on; with tiling off they print ``tiling is off (use `erwin tiling on`)``.

## start, stop, restart

```bash
erwin start
erwin stop
erwin restart
```

`start` starts erwin in the background and prints its pid. If erwin is already running, it says so and does nothing. Either way it checks that erwin can reach the windows: if `access` (see [status](#status)) needs fixing, `start` prints the fix and exits with status 1, leaving erwin running; a locked screen gets a note. `restart` checks the new erwin the same way.

`stop` asks erwin to quit, which puts every window back where it was, and waits until it has. It is not an error if erwin isn't running.

`restart` stops erwin and starts it again, keeping every window where it is and on its workspace (see [Restarting](#restarting)): use it after `make build` or `make install`. An `erwind` from before restarts kept windows can't hand them over; it is stopped normally, its windows go back where they were, and `restart` says so. When the new `erwind` runs from elsewhere than the old one (from `Erwin.app` instead of the bare `erwind`, or another copy of the app), it holds a permission of its own, maybe not yet given, and couldn't move parked windows until then: the old one puts every window back where it was and still hands its workspaces over, and the new one puts the windows back on their workspaces once it has the permission. `restart` says so.

An `erwind` started before these commands existed can't be stopped this way; `erwin` says so. Stop it once with `pkill erwind` (or Ctrl-C), then use `erwin start`.

### Starting

`erwin start` runs the `erwind` that sits in the same folder as `erwin` (after following symlinks), detached from the terminal: closing the terminal doesn't stop it. Its output goes to `~/.erwin/erwin.log`, which starts empty on every start; the previous run's log is kept as `~/.erwin/erwin.log.1`. `erwin start` waits until `erwind` answers, at most 10 seconds, and shows the end of the log if `erwind` exits right away. It then checks that `erwind` can reach your windows (see `access` under [status](commands.md#status)), waiting up to 4 seconds for apps that haven't answered yet, and fails with the reason and the fix if it can't. `erwind` keeps running then.

You can also run `erwind` yourself in a terminal, which keeps its output there; that's handy for debugging.

If a `Erwin.app` sits in the same folder as `erwin` (Homebrew and `make install` put it there), `erwin start` launches it instead, through macOS, without taking the focus. An installed one runs from a copy in `~/Applications`, where Spotlight finds it: `erwin start` and `restart` copy it there when the copy is missing or another build, and say so; `erwin status` warns when a new build waits next to `erwin`. You can also start `erwind` by opening Erwin from Spotlight. `erwind` then runs as an app of its own and needs the permission for `Erwin.app`, not for the terminal, and `erwind` opens `~/.erwin/erwin.log` itself. `erwin start` hands it `ERWIN_SOCKET`, `ERWIN_CONFIG`, `PATH`, `EDITOR` and `VISUAL`, which macOS wouldn't pass on.

### Stopping

`erwin stop`, Quit in the menu, Ctrl-C in the terminal running `erwind`, or SIGTERM (`pkill erwind`) all stop it cleanly: erwin puts every window it moved back where it was, parked windows included. Its workspaces (windows, order, focus, layouts, floated windows) stay in `~/.erwin/erwin.state.json`, which erwin writes a couple of seconds after each change and again as it stops. The next `erwin start` carries on from that file, until the Mac restarts: every window it names goes back to its workspace, and the others join the current workspace, or their app's assigned workspace. A crash or `kill -9` skips putting the windows back, and windows of other workspaces stay parked at the edge of the display. Run `erwin start` to get them back: it carries on from the file as well, so each window comes back to its workspace, and `erwin stop` afterwards puts it where it was before erwin first moved it.

### Restarting

Restarting with `erwin restart` is different: the old `erwind` writes its workspaces to the same file but leaves every window where it is. The new `erwind` carries on from that file, so nothing moves and every window stays on its workspace. Windows closed in between are left out; windows opened in between join the current workspace, or their app's assigned workspace.

If a start stops while it is putting the workspaces back, the next one drops the file and starts afresh, and a notification says so. To start afresh yourself, run `erwin stop`, remove `~/.erwin/erwin.state.json` (next to the socket, if `ERWIN_SOCKET` moves it), then `erwin start`.

**After a rebuild** the running `erwind` is still the old version, and a newer `erwin` may send it commands it doesn't know (`unknown request: erwind is probably older than erwin`). `erwin status` warns when the `erwind` binary has changed since it started. Run `erwin restart`.

Only one `erwind` can run per socket. Starting a second one fails with `already running`.

## status

```bash
erwin status
```

```
erwind is running (pid 4711, up 2h 5m)
  version 0.1.0
  binary  /Users/you/.local/bin/erwind
  config  /Users/you/.config/erwin/erwin.toml
  tiling  on
  access  sees the windows
  input   swipes, pointer moves, modifier key, mouse buttons
```

`tiling` is `on`, `off` or `waiting for Accessibility permission`. `access` says whether erwin can reach the windows:

| `access` | Meaning |
| --- | --- |
| `sees the windows` | All is well. |
| `no Accessibility permission` | Grant it; erwin starts by itself once it's there. |
| `Accessibility calls refused although the permission is on` | The permission's entry is probably stale; a warning says how to fix it. |
| `sees none of the windows on screen` | erwin tracks windows but none of those on screen: the same fix. |
| `waiting for the screen to be unlocked` | macOS shows no windows while the screen is locked; erwin starts once it is unlocked. |
| `some apps haven't answered yet` | Right after a start; erwin is still trying them. |

`input` lists what erwin listens for, as the config asks: `swipes` (`gestures`), `pointer moves` (focus follows mouse and the resize cursor over gaps), `modifier key` and `mouse buttons` (dragging with the modifier or in a gap); `none` when it listens for nothing. `(refused by macOS)` follows a listener macOS wouldn't allow. macOS turns a listener off when erwin is slow to answer it (just after waking from sleep, say); erwin turns it back on within 2 seconds, and a line under `input` says how often and when last, such as `swipes turned off by macOS once (last 5m ago), turned back on`.

 If the `erwind` binary has changed since it started, or `erwind` is another version than `erwin`, a warning suggests `erwin restart`. Exits with status 1 if erwin isn't running.

## logs

```bash
erwin logs                  # the last 50 lines, then new ones as they come; Ctrl-C ends it
erwin logs | grep pointer   # the last 50 lines
erwin logs --level debug    # more detail, from now on
```

Shows the end of `~/.erwin/erwin.log` (with `ERWIN_SOCKET`, the log next to that socket) and keeps following it, across `erwin restart` too. When its output isn't a terminal, it prints the last 50 lines and exits. It reads the file, so it works while erwin isn't running, and shows what the last run wrote. An `erwind` run by hand in a terminal logs to that terminal, not to the file.

The log holds warnings and errors unless you change [`log.level`](configuration.md), so it can stay quiet for a long time. `--level` first does `erwin config set log.level <level>`, and needs erwin running. The level stays after you press Ctrl-C, until the config file is read again (a save that changes it, or `erwin config reload`) or until erwin stops or restarts: `debug` writes many lines a second to the file while it lasts.

## ping

```bash
erwin ping
```

Prints `pong` if erwin is running.

## tiling

```bash
erwin tiling on
erwin tiling off
erwin tiling toggle
```

`tiling off` stops erwin from moving windows. Windows on the current workspace stay where they are, and windows parked on other workspaces come back to where they were before erwin moved them. Use it when something goes wrong, or before arranging windows by hand.

`tiling on` tiles every eligible window onto the current workspace, keeping the order the list had before. Windows opened while tiling was off go to their app's assigned workspace, if it has one.

## overview

```bash
erwin overview show
erwin overview hide
erwin overview toggle
```

`overview show` shows every display's workspaces side by side (more than four on several lines, `overview.wrap-at`), or with `workspaces.axis = "vertical"` one above the other in a column, the numbers or names (`workspaces.<n>.name`) down the left edge of the display, each as a miniature of the display with its windows in it, scaled evenly so they keep their shape and their controls shrink with them. Windows of a workspace that isn't on screen show where they are when it is, not where they wait parked. The windows of a workspace stand a little apart (`overview.shrink`, `overview.spread`); windows on top of each other, such as those of a workspace in the `full` layout or a pile of floating windows, fan out from the bottom left to the top right of the space they share (the whole workspace for `full`, reaching a little past it, the front one at the bottom left as far as the last one at the top right), so as much as can be of each one behind shows. All this is over your wallpaper, blurred a little (`overview.blur`). The current workspace of each display has a border. It opens by zooming out of the current workspace, the other workspaces coming in from beside it, and closes by zooming into the one you choose (`animations.overview`, see [Configuration](configuration.md)). The menu bar stays visible.

With `gestures.overview` set, the swipe it names on the trackpad shows it too: up (or left) shows it, down (or right) hides it. `"swipe-3"` is three fingers up and down; with `workspaces.axis = "vertical"`, where three fingers up and down switch workspaces, give it four (`"swipe-4"`); a sideways one (`"swipe-3-horizontal"`) also needs `gestures.scroll` off that swipe, as it scrolls a strip sideways. The overview follows your fingers: it opens as far as they have gone, and when you lift them it opens the whole way if they went more than half of `gestures.overview-distance`, or with a quick flick, and closes again otherwise. Swiping back closes it into the workspace the border is on (see below).

Click a workspace, or type its number (1 to 9), to switch to it and close the overview; Esc or a click beside the workspaces closes it into the current workspaces. Move the pointer onto a workspace and it is selected: its border moves there and the workspace grows a little, and swiping the overview's swipe back, Return, `overview hide` or `toggle` then closes into it, while Esc still goes back. With nothing selected, Return closes into the workspace the border is on. Only a clear move counts, a little more than 20 points, so where the pointer happens to rest when the overview opens selects nothing; between the workspaces the selection stays. While it is shown, a sideways swipe moves between the workspaces of the display under the pointer, as it does outside the overview, except that it goes round, from the last workspace to the first and back: the border follows your fingers, sliding out past the end of a line and in at the start of the next, and the workspace it settles on comes into view behind the overview. With `workspaces.axis = "vertical"` a swipe up or down does this instead, fingers up towards the next workspace. There a workspace in the [`strip` layout](layouts.md#strip--experimental) shows its whole strip: the windows out of view lie beside its workspace, out towards the sides of the display, where they fade out, and the border marks what is in view. A sideways swipe scrolls the strip of the workspace with the border (the selected one, or else the current one), as it does outside the overview: its windows slide under the border and settle on a column when you lift your fingers, and the overview closes into that view. On a workspace in another layout a sideways swipe does nothing. A click on a window beside the border picks its workspace. A column shows `overview.column-length` workspaces (3 unless set); a display with more scrolls its column to keep the border in the middle, stopping at the ends, with a sliver of the next workspace showing where there are more. [`workspace focus`](#workspace-focus) does the same, so a key bound to it moves the border too. Any other `erwin` command that changes windows closes the overview (`window list`, `status`, `config` and `debug` don't), and while it is shown, focus doesn't follow the mouse and drags do nothing. `overview hide` closes it into the workspace the border is on, and `toggle` shows it or hides it, which suits a key binding.

The miniatures are pictures of the windows, taken when the overview opens: they don't change while it is shown. With `overview.pictures = "live"` they do: each window is streamed from the moment the overview is open, so a video keeps playing in its card, and the screen sharing item shows in the menu bar until it closes. Taking them needs the Screen Recording permission, for the same app that has the Accessibility permission (see [Permissions](getting-started.md#permissions)). Without it, the overview shows each window as an outline with its app's icon, over the wallpaper's picture file, and fades in rather than zooming out of the screen as it is; `overview show` says why, and when the overview closes, macOS asks for the permission, after the command and after a swipe. With `overview.pictures = "outlines"` it shows outlines with the permission too, and never asks. A window whose picture can't be taken shows its outline too; if the permission is taken away while erwin runs, every window does until `erwin restart`, since macOS tells a running erwin it still has it. A tab group shows its tab in front; minimized windows and windows in native fullscreen aren't on a workspace, so they don't show.

## window list

```bash
erwin window list
erwin window list --json
```

Shows every window erwin knows about, one per row:

| Column | Meaning |
| --- | --- |
| `ID` | The system's window number |
| `WORKSPACE` | The workspace (from 1) the window is tiled on, or `-` |
| `SLOT` | The position in that workspace's tiling list (1 is the master), or `-` |
| `APP` | The application |
| `TITLE` | The window title |
| `FRAME` | Position and size, as `x,y widthxheight` in points from the top-left of the main display |
| `DISPLAY` | The physical display the window is on |
| `FLAGS` | Any of `focused`, `min` (minimized), `full` (native fullscreen), `hidden` (its app is hidden; it shows its workspace but no slot), `unlisted` (its app doesn't list it: on another Space, or a hidden tab; it shows its workspace but no slot), `floated` (floated with `window float`, or on a workspace in the `float` layout), `dialog`, `float` (a floating panel), `other` (a window that is never tiled) |

`--json` prints the same information as a JSON array, for scripts.

## window focus

```bash
erwin window focus next    # the next window in the list (wraps to the first)
erwin window focus prev    # the previous window (wraps to the last)
erwin window focus master  # the first window
erwin window focus left    # the nearest window on the left
erwin window focus right   # the nearest window on the right
erwin window focus next-tab  # the next tab of the focused window's tab group
erwin window focus prev-tab  # the previous tab
erwin window focus next --within display  # past the last window, on to the next workspace
erwin window focus next-tab --within display  # past the last tab, on to the next workspace
```

Focuses a window on the current workspace and brings its app to the front. `next` and `prev` go to the floated windows too, each in its place in the list, unless `focus.floating` in the [configuration](configuration.md) is `"skip"`; they count from the window that had the focus last, floated or tiled, and never go to the windows of a hidden app. A floated window focused this way comes to the front, over a tiled one it overlaps. `master` focuses the first tiled window, or the first window when none is tiled. In the `float` layout no window is tiled, so `next` and `prev` walk every window, floated with `window float` or not, whatever `focus.floating` says.

`left` and `right` go by where the windows are, not by the list, and stop at the last window on that side. In the nearest column there they pick the window whose middle is nearest in height, and of two as near the one you used last. In the [`pages` layout](layouts.md#pages--experimental) they go to the window you used last in the next column, past the page's edge on to the next page. They go to tiled windows only and count from the focused tiled one; in the `float` layout they go from window to window. They take no `--within`.

`next-tab` and `prev-tab` show the tab after or before the one shown in the focused window's native tab group (Ghostty, Finder, TextEdit, Terminal), as clicking it would; the tab takes the group's slot and the focus. Past the group's last tab, `next-tab` moves on to the next window in the list and, if that is a tab group, shows its first tab; past the first tab, `prev-tab` moves to the previous window and shows its last tab. So the two walk every tab of the workspace in order, and `prev-tab` always goes back to where `next-tab` came from. A window without tabs counts as one tab, so there `next-tab` is `next`. `next` and `prev` go from window to window, never through the tabs of a group, unless `focus.tabs` in the [configuration](configuration.md) is `"within"`: then they walk the tabs just as `next-tab` and `prev-tab` do, and one pair of keys goes through every window and tab. `master` never walks tabs.

`--within` says how far `next` and `prev` reach. `workspace`, the default, keeps them on the current workspace, wrapping around its list. With `display`, past the last window they go on to the next workspace of the display that has a window, which slides into view, and focus its first window (`prev`: the previous workspace and its last window); empty workspaces are skipped, and past the last workspace they go round to the first. With `all`, they go on to the next display's workspaces, display after display, as [`workspace focus --within all`](#workspace-focus) does. With `focus.tabs = "within"`, they go on after the last tab of the last window, and a tab group they enter shows its first tab (`prev`: its last). `next-tab` and `prev-tab` take `--within` too and reach as far, whatever `focus.tabs` says. `master` takes no `--within`.

## window swap

```bash
erwin window swap next
erwin window swap prev
erwin window swap master
```

Swaps the focused window with its neighbour in the list (wrapping around) or with the master, then re-tiles. The two windows slide into each other's slots, changing size on the way, taking `animations.swap` milliseconds (0 swaps them at once). The focused window moves and keeps the focus. If the focused window already is the master, `window swap master` swaps it with the second window. While the focused window floats, nothing changes and `erwin` says so.

In the `strip` and `pages` layouts, where the other end of the list is out of view, it stops at the ends instead of wrapping around.

In the `pages` layout the two trade places only on the same page. At the page's edge the focused window goes over to the next page alone. The opposite command takes back the last swaps.

## window move

```bash
erwin window move left
erwin window move right
```

Moves the focused window to that side, over `animations.swap` milliseconds. It trades places with the window `window focus left` or `right` would go to by where the windows are; with none there, nothing changes and `erwin` says so. While the focused window floats, or in the `float` layout, it does nothing either.

In the `pages` layout it moves to the column on that side instead, and the other windows of both columns make room:

- It lands at the height it had: from the bottom of a column to the bottom of the next.
- Alone in its column, it changes sides with a column it can't join without leaving the page as one stack (with `layouts.pages.min-columns = 1`, it joins it).
- Past the page's edge it joins the next page there. With no page on that side it gets one of its own; out of a stack at the very left it gets a column first.
- With `layouts.pages.max-columns = 3`, it takes a free column first.

No other window changes page, and the opposite command takes back the last moves, until you use another command or focus another window. Like the layout, this is experimental.

## window promote, window demote

```bash
erwin window promote
erwin window demote
```

Move the focused window between the master section and the stack of the `tall` layout. `window promote` moves a window from the stack to the bottom of the master section, which then holds one more window, stacked in the left column; promoting the last window of the stack leaves one column. `window demote` moves a window from the master section to the top of the stack. Demoting the only master gives its place to the window after it. The windows slide to their new slots as in [`window swap`](#window-swap), taking `animations.swap` milliseconds. A window that already is in that section stays where it is and `erwin` says so; in another layout `erwin` says that only `tall` has a master section. Each workspace keeps its own master section; when a master closes, the section shrinks with it. While the focused window floats, neither command changes anything.

## window float

```bash
erwin window float on      # float the focused window
erwin window float off     # tile it again
erwin window float toggle  # float it if it is tiled, tile it if it floats
```

`on` takes the focused window out of tiling, leaving it in its place in the workspace's list without a slot, and moves it 30 points toward the middle of its display, so none of its edges lines up with the tiled windows behind it. Along a side where the window reached from edge to edge it can't move, so it shrinks instead, leaving 60 points free on both ends: the only window on a workspace shrinks on every side, the right one of two side by side moves left and gets shorter; `off` puts a floated window back into its slot, in the place in the list it had. The window and the windows that make room for it or take its place slide over `animations.retile` milliseconds. If the window already is in that state, nothing changes and `erwin` says so (`already floating`, `already tiled`). Windows that are never tiled (dialogs, panels) can't be floated. In the `float` layout every window already floats where it is, so `on` and `off` move nothing: they only decide whether the window keeps floating once the workspace has another layout.

## window close

```bash
erwin window close
```

Closes the focused window, as its close button does: the app keeps running, and an app with unsaved changes may first ask whether to save them. The rest of the workspace re-tiles once the window is gone, the windows sliding into their new slots over `animations.retile` milliseconds, and the window that takes its place in the list gets the focus (the new last window if it was last), whichever window its app would pick. In the `pages` layout, a window left on the same page comes first, and closing a page's only window goes back to the window you used last on the page before (or after, from the first page). A floated window hands the focus to its workspace's focused window, and a workspace left empty keeps none. The same goes however the focused window closes: its close button, cmd-W or its app quitting. With tiling off, macOS decides which window gets the focus next. It closes any focused window, tiled, floated or never tiled, and works with tiling off. A window without a close button (some panels) can't be closed this way.

## window shrink, window grow

```bash
erwin window shrink   # full → half → 2, 3, 4 windows in the column
erwin window grow     # back: one window fewer in the column, then half → full
```

In the `strip` and `pages` layouts, `shrink` brings one more window to the focused one and `grow` makes room around it, one step at a time. In another layout both do nothing and say so. The windows slide into their new places as in a swap, changing size on the way, over `animations.swap` milliseconds. Like the two layouts, these commands are experimental and may change.

### In strip

Changes the focused window's column by one step and prints where the window is now, such as `half, 2nd of 3 in its column` (a width set [with the mouse](features.md#resizing-with-the-mouse) shows as a percentage, `70%`). A column resized with the mouse first steps to the nearest width on the ladder in the direction you go: `shrink` turns a wider column half, `grow` a narrower one half, and only the next press goes on from there. The strip scrolls along when the step moves the view.

| The focused window's column | `window shrink` | `window grow` |
|---|---|---|
| the whole width, one window | half the width | already as wide as it gets: nothing changes |
| wider than half but not the whole width, one window | half the width | the whole width |
| wider than half, several windows | half the width | lets the bottom window out |
| half the width, one window | pulls in the next column's top window | the whole width |
| half the width, 2 or 3 windows | pulls in the next column's top window | lets the bottom window out |
| half the width, 4 windows | at most 4: nothing changes | lets the bottom window out |
| narrower than half, 1 to 3 windows | pulls in the next column's top window | half the width |
| narrower than half, 4 windows | at most 4: nothing changes | half the width |

The steps go by the width you see. A window that keeps its own width ([layouts](layouts.md)) skips a step it wouldn't change: `grow` on one that can't get wider goes on to letting a window out, or says `the window is already as wide as it gets`, and `shrink` on one that can't get narrower pulls in the next window.

The windows of a column are equally high unless you changed their heights with the mouse, in their order in the list, and the focused window keeps its place. A window pulled in takes the column's width. `window swap` moves windows through the columns without changing them, and a new window opens as a column of its own after the focused window's column. `shrink` pulls in the next column's top window whatever its width was; in the last column there is nothing to pull in. `grow` lets out the bottom window, even when it is the focused one, as a column of its own beside the column, half the width.

A window that closes, is minimized or moves to another workspace leaves its column, which gets one shorter; one that floats or whose app is hidden comes back into its column when it tiles again, or starts the next column if that one holds 4 windows by then. A window moved to another workspace arrives as a column of its own, as wide as its column was there. The columns are kept while the workspace is in another layout.

### In pages

| | `window grow` | `window shrink` |
|---|---|---|
| with a window below the focused one and a column on its right | the bottom window moves to that column | the next column's top window moves below |
| with a column on its right | the last column moves to a page of its own | the next column's top window moves below |
| in the last column, with others in it | the bottom window moves to a page of its own | the next page's first window moves below |
| alone in the last column | the first column moves to a page of its own | the next page's first window moves below |
| alone on its page | already as wide as it gets: nothing changes | the next page's first column comes in beside it |

With `layouts.pages.max-columns = 3`, a page with a free column uses that one first: `grow` gives it to the bottom window and `shrink` fills it from the next page. With the default `min-columns = 2`, neither leaves a page as one stack of windows, so a step that would goes one window further, and with nothing left to bring in `shrink` does nothing. `shrink` only ever brings windows that come later in the list, and the order of the list stays.

`shrink` takes back the last presses of `grow`, one at a time, and `grow` those of `shrink`, until you use another command or focus another window.

## window move-to-workspace

```bash
erwin window move-to-workspace next
erwin window move-to-workspace 2
erwin window move-to-workspace prev --follow
erwin window move-to-workspace next --within all  # past the display's last workspace, on to the next display
```

Sends the focused window to another workspace, where it becomes the focused window. Without `--follow` the window slides away towards its new workspace (to the right for `next`, to the left for `prev`), while the remaining windows slide into their new slots (taking `animations.retile` milliseconds), and you stay on the current workspace. With `--follow` you switch to the target workspace along with the window: the workspaces slide underneath the window while it stays in sight, and it then travels straight to its slot there, changing size on the way, landing last in the room the new workspace makes for it. Move it again before the slide is done (back, say) and it turns around from where it is. On a display with another display beside it, the switch is instant. Sending away the last window of the current workspace leaves no window focused, as on any empty workspace.

`next` and `prev` count from the window's workspace and reach as far as `--within` says: `display`, the default, wraps around the display's row; `all` goes on along every display's row, display after display, so past the last workspace of a display comes the first of the next display, and past the last display the first workspace of display 1. A window sent to another display's workspace goes there as with a number: if that workspace is on screen, it travels across into its slot there, as with `window move-to-display`, or else it travels across to its parking spot there, past that display's free edge, while the windows it leaves close the gap, and that display goes on showing what it shows; with `--follow`, that display gets the focus and slides to that workspace, and the window travels across into its slot over the slide, landing last, while the windows it leaves close the gap (on a display with another display beside it, where switches are instant, it goes there at once).

A tiled window goes in after the window focused on the target workspace, or, if it was sent away from that workspace before, back to the place it left: moved there and back, it ends where it started, even if windows joined, left or were reordered meanwhile. The same goes for `window move-to-display` and for a window dragged to another workspace and moved back by command.

A floated window goes on floating: it goes last in the target workspace's list and comes back where it floated when that workspace is shown (on another display, to the same place relative to that display, scaled with it: centred stays centred, against an edge stays against it). Sent to another display, it travels there as a tiled window does, to where it floats there instead of into a slot; with `--follow` on one display it stays where it floats while the workspaces slide underneath. A window on no workspace, such as a dialog, can't be moved.

## window move-to-display

```bash
erwin window move-to-display 2
erwin window move-to-display next --follow
```

Sends the focused window to the workspace on screen on another display. It goes in after the window focused there (or back to its place, if it was sent away from that workspace before: see [`window move-to-workspace`](#window-move-to-workspace)), travels across into its slot there and becomes that workspace's focused window: the windows there make room and those it leaves close the gap, then it lands, all over `animations.retile` milliseconds (0 moves them at once; a workspace in the `strip` layout on either display moves at once too). It crosses the border between the displays in one jump. Without `--follow` the focus stays on the window's old display (on the window that last had focus there, or none if the workspace is now empty); with `--follow` the focus goes along with the window. `next` and `prev` count from the window's display and wrap. To send a window to a workspace that isn't on screen, use `window move-to-workspace` with its number.

A floated window goes on floating, last in that workspace's list, and travels to the same place relative to the other display: centred on a smaller display, it lands centred on a larger one, and against an edge it stays against that edge. Its size scales with the display, keeping its shape: on a display with twice the area it is about 1.4 times as wide and as tall, and back on the first one it has its old size again (unless it had to be shrunk to fit). An app can round the size it is given, as terminals do to whole rows. A window on no workspace, such as a dialog, can't be moved.

## workspace focus

```bash
erwin workspace focus next  # the next workspace (after the last comes the first)
erwin workspace focus prev  # the previous workspace (before the first comes the last)
erwin workspace focus 3     # workspace 3 (workspaces are numbered from 1)
erwin workspace focus next --within all  # past the display's last workspace, on to the next display
```

Switches to another workspace. The current windows slide out and are parked, the target workspace's windows slide in (with `workspaces.axis = "vertical"`, the windows jump and, with `slides.mode = "pictures"`, pictures of them slide up or down), and focus goes to the window that last had focus there, floated or tiled. On an empty workspace no window has focus (erwin itself becomes the active app), so what you type doesn't reach a parked window. Floated windows slide out and in with their workspace; on a workspace with only floated windows, focus goes to one of them.

`next` and `prev` reach as far as `--within` says: `display`, the default, keeps them on the focused display's row; `all` goes on along every display's row, display after display. Past the last workspace of a display, `next --within all` focuses the next display and shows its first workspace there, switching to it if that display shows another one; past the last display it goes back to the first workspace of display 1. With one display both are the same. To go to another display whatever it shows, use [`display focus`](#display-focus).

Focusing a parked window yourself, for example with Cmd-Tab, also switches to its workspace, a floated one too.

With `workspaces.notice = true`, each switch briefly shows the workspace's number ("Workspace 3"), or its name if it has one (`workspaces.<n>.name`), in the middle of the display, so a switch where nothing moves, between two empty workspaces or with the only window moved along, still shows.

## workspace move-to-display

```bash
erwin workspace move-to-display 2
erwin workspace move-to-display next
```

Moves the focused display's current workspace, with its windows, layout and number, to another display. There it joins the row in number order, comes on screen and gets the focus; the workspace that was on screen there is parked. The display it left shows its next workspace (or the previous one if it was the last). Nothing slides: the windows jump.

The workspace belongs to its new display from then on: if that display is unplugged, the workspace waits on display 1, and it goes back when the display returns, also after `erwin restart`. `erwin config reload` keeps it there too. A display's only workspace can't be moved away.


## workspace retile

```bash
erwin workspace retile
```

Puts every tiled window on the current workspace back into its slot, for example after an app moved or resized one of its windows itself. Windows you drag with the mouse snap back on their own (see [Resizing with the mouse](features.md#resizing-with-the-mouse)).

## layout set, layout next

```bash
erwin layout set tall
erwin layout set grid
erwin layout set full
erwin layout set hstack # side by side
erwin layout set vstack # above each other
erwin layout set strip  # experimental
erwin layout set pages  # experimental
erwin layout set float
erwin layout next       # the next layout of layouts.cycle: tall, grid, full, tall, ...
```

Sets the layout of the current workspace and prints its name, and briefly shows the name in the middle of the display (`layouts.notice` in the [configuration](configuration.md) turns that off). `strip` and `pages` are experimental (see [Layouts](layouts.md#strip--experimental)), so `layout next` leaves them out unless `layouts.cycle` in the [configuration](configuration.md) lists them; it leaves out `hstack`, `vstack` and `float` too. From a layout the cycle doesn't list, `layout next` goes to the cycle's first.

## layout ratio

```bash
erwin layout ratio +0.05  # widen the master column
erwin layout ratio -0.05  # narrow it
```

Changes the master column's share of the width in the `tall` layout. The sign is required. Only `tall` has a master ratio: in any other layout `erwin` says so and nothing changes. The ratio starts at 0.5 and stays between 0.1 and 0.9; at a limit, `erwin` says so and nothing moves.

## display focus

```bash
erwin display focus 2     # display 2 (the main display is 1; see Display)
erwin display focus next  # the next display (after the last comes the first)
erwin display focus prev  # the previous display (before the first comes the last)
```

Makes another display the focused one, so the commands that follow act on it, and focuses the window that last had focus on its current workspace. Nothing moves, not even the pointer. If that workspace is empty, no window has focus, as after `erwin workspace focus` to an empty workspace. With one display, `next` and `prev` stay on it.

## config get

```bash
erwin config get gaps.inner                           # 8
erwin config get gaps                                 # the [gaps] table
erwin config get 'apps."com.mitchellh.ghostty".icon'  # quote names with dots
erwin config get                                      # every setting
```

Prints the setting erwin uses now, named as in the [config file](configuration.md): the file's value, the default, or what `config set` changed. A table of settings prints as the file would write it, and no name prints every setting, defaults included, as a file erwin would read the same way. App names ignore case. A setting that isn't set (an app's `icon`, a display's `workspaces`) is an error, as is a name that isn't a setting.

## config set

```bash
erwin config set gaps.inner 8
erwin config set layouts.default strip            # a word needs no quotes
erwin config set layouts.cycle '["tall", "strip"]'
erwin config set apps.Slack.workspace 3
```

Changes one setting until erwin stops or reads the file again (a save that changes it, or `erwin config reload`), to try a setting without editing the file; `erwin restart` drops it too. It takes effect as if the file said so, and is checked as the file is: a value that can't be used is an error and changes nothing. Values are written as in the file (`8`, `true`, `"tall"`, `[1, 2]`); a word without quotes is a string. `erwin status` lists the settings `config set` changed.

## config reload

```bash
erwin config reload
```

Reads the config file again and applies it, dropping what `config set` changed. erwin does the same by itself whenever the file is saved with a change, so you need this only to apply the file by hand. Windows on the current workspace move to their new frames at once; the other workspaces use the new settings when you switch to them. With tiling off, nothing moves until you turn it back on.

Prints `reloaded <path>`. If the file has an error, `erwin config reload` prints it with its line number, exits with status 1, and the current settings stay, `config set` changes included. erwin also posts the error as a [notification](troubleshooting.md#notifications). If there is no file, the defaults apply.

## config edit

```bash
erwin config edit
erwin config        # the same
```

Opens the config file in an editor, writing the sample config there first if there is none. In a terminal with `$VISUAL` or `$EDITOR` set, it runs that editor right there and waits for it; each save applies at once, and when you quit the editor after changing the file, it runs `erwin config reload` and prints what that prints. If erwin isn't running, it edits the file erwin would read (`ERWIN_CONFIG` or `~/.config/erwin/erwin.toml`) and doesn't reload.

Run from a hotkey, without a terminal, or with neither variable set, it asks `erwind` to open the file as the menu's Open config does: with [`editor.command`](configuration.md) if you set it, else in `$VISUAL` or `$EDITOR`, else in the first of `nvim`, `hx`, `micro` and `kak` that is installed, else in your default text editor. vim, vi and nano aren't looked for: they come with macOS, so having them doesn't say you use them.

macOS has no setting for a default terminal, so a terminal editor opens in the first of: one of Ghostty, iTerm2, kitty, WezTerm and Alacritty that you made open `.command` scripts (iTerm2's Make iTerm2 Default Term does); one of those that runs, then Terminal if it runs; one of those that is installed; Terminal. Set `editor.command` to choose yourself.

It prints `opened <path>`, and needs erwin running. Each save applies at once.

## debug at

```bash
erwin debug at            # where the pointer is
erwin debug at 300 400    # a point in screen coordinates: from the top left of the main display
erwin debug at --json
```

Shows what erwin sees at a point on screen and what it would do there, for finding out why [focus follows mouse](features.md#focus-follows-mouse) or [dragging with the modifier](features.md#moving-and-resizing-with-the-modifier) does nothing: the display the point is on and its visible frame, the window on top there with its workspace (as erwin sees it: windows that clicks go through, such as the Dock's, which covers its whole display, or the cursor while the screen is shared, are left out; a window erwin doesn't track is named by the app or process that owns it), whether a menu is open, whether a slide, swipe or drag is under way, and whether tiling is on. The last two lines say whether a press with the modifier would grab the window and whether focus would follow the mouse to it, each with the reason when not:

```
point        300,300, on display 1, visible frame 55,39 1745x1130
on top       window 10705 (Ghostty "~"), layer 0, workspace 1
menu open    no
interaction  idle
tiling       on
modifier     option
grab         yes, window 10705
focus        no: the window on top has the focus already
```

To check a point the pointer has to be at, such as over a window, run it after a pause and move the pointer there meanwhile: `sleep 3; erwin debug at`. Like every `debug` command, its output may change in any release.

## debug windows

```bash
erwin debug windows
erwin debug windows --json
```

Reads every window erwin tracks again and shows where that differs from what erwin believes: whether a window is minimized, fullscreen or hidden, its frame, its title and its kind. erwin reads a window again only when its app reports a change, so a change it missed (a window that stays in the layout after being minimized, for example) shows here:

```
13595  Ghostty  minimized  erwind: no  macOS: yes
windows erwind doesn't track:
  14001 Finder "Copy", dialog
apps erwind can't observe: Busy
```

Two lines are about the focus, both naming the window macOS focuses now in the first column and under `macOS:`. A `focus` line means erwin has another window (or none) as focused: it missed macOS reporting the change, so commands such as `window close` act on that other window. A `workspace-focus` line means the window's workspace has another window as focused, the one `window focus` and `window swap` act on. Right after an `erwin` command moves the focus, either can show for a moment, until macOS reports the new focus. If macOS reports no focused window, the focus isn't compared.

After the differences come the windows of the apps erwin observes that it doesn't track, and the apps it couldn't observe at all, whose windows it therefore leaves alone. Some apps refuse while none of their windows is on screen; erwin tries again when such an app comes to the front. When everything matches it prints `no differences in <n> windows`. It moves nothing and changes nothing; `erwin restart` reads every window again.

## Exit status and errors

| Exit status | Meaning |
| --- | --- |
| 0 | The command succeeded. Any message is printed to standard output. |
| 1 | erwin refused or failed (for example `no tiled windows`), isn't running, or has no Accessibility permission; for `start` and `restart`, also when erwin can't reach the windows. The reason is printed to standard error. |
| 2 | The command line is wrong. `erwin` prints what's wrong, followed by the usage summary. |

If some windows couldn't be moved (an app refused, or a window closed meanwhile), or the window that should get the focus refused it, the command still succeeds and prints what it did followed by what went wrong, for example `workspace focus 2; 1 window could not be placed` or `workspace focus 2; cannot focus window 4242: …`.

`tiling on` and `tiling off` also succeed before Accessibility permission is granted: erwin remembers the choice and applies it once it starts, and the reply says so.

## Environment

| Variable | Meaning |
| --- | --- |
| `ERWIN_CONFIG` | Path of the config file. Default: `~/.config/erwin/erwin.toml`. |
| `ERWIN_SOCKET` | Path of the socket `erwin` and `erwind` talk over. Default: `~/.erwin/erwin.sock`. Set the same value for both to run a separate instance. `erwin start` writes the log next to it, with `.log` instead of `.sock`. |
