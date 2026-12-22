# Changelog

erwin follows [semantic versioning](https://semver.org). Before 1.0, a minor version (0.x) may
change commands, the config file and the socket protocol; the entry says how.

## 0.10.0 (2026-12-22)

Workspaces survive a stop, a crash and a restart of the Mac; they can lie one above the other;
workspace switches can slide as pictures; each trackpad gesture can be set; a saved config file
applies at once; and the experimental strip layout gets new commands and mouse resizing.

**Changed, and may need a change of yours:**

- `gestures.swipe` and `gestures.fingers` are gone, and `gestures.overview` is no longer `true` or
  `false`. `gestures.workspaces`, `gestures.scroll` and `gestures.overview` each name a swipe:
  `"swipe-3"` or `"swipe-4"`, with `-horizontal` or `-vertical` to choose the way, a list of them,
  or `"off"`. **A config file with the old settings is refused**, with a message naming what
  replaced them, and erwin starts with its defaults until it is changed: `swipe = false` becomes
  `workspaces = "off"` and `scroll = "off"`, `fingers = 4` becomes `workspaces = "swipe-4"` and
  `scroll = "swipe-4"`, and `overview = true` becomes `overview = "swipe-3"` (or `"swipe-4"`).
- `window size` is replaced by `window shrink` and `window grow`, in the strip layout. Change key
  bindings that use it.
- The socket protocol changes with them: run `erwin restart` after updating, so that `erwin` and
  the erwin in the background are the same version.
- `erwin start` after `erwin stop` now puts windows back on their workspaces instead of starting
  afresh. To start afresh, remove `~/.erwin/erwin.state.json` in between.
- `window move-to-workspace prev|next` counts from the window's own workspace, as the docs said,
  not from the one on screen (#246).

**Workspaces and windows**

- erwin writes its workspaces down while it runs and when it stops, and every start carries on
  from them, after a crash too. After the Mac restarts, a window is found again by its app if the
  app had one window, also when the app opens it up to 3 minutes later (#241). A notification at
  each start says what came back.
- `workspaces.axis = "vertical"` puts a display's workspaces one above the other: a swipe up or
  down switches them, and the overview shows them as a column (`overview.column-length`).
- `slides.mode = "pictures"` slides pictures of the windows at a workspace switch or swipe while
  the windows themselves jump underneath: smooth with many windows or a slow app, and also on a
  display with another beside it, where switches were instant (#25). It needs the Screen Recording
  permission. `slides.scale` sets how far the workspaces shrink on the way.
- `workspaces.notice = true` briefly shows "Workspace 3" on the display at each switch (#259).
- A window sent to another workspace with `--follow` stays in sight and travels to its slot while
  the workspaces slide underneath. One sent to another display travels there instead of jumping,
  and a floated window keeps its relative place and scales with the display.
- A window moved back to a workspace takes the place it left there.

**Config, commands and notifications**

- The config file is read again as soon as it is saved; `config reload` is no longer needed after
  an edit. `erwin config` alone opens the file, as `config edit` does.
- A command that fails from a hotkey posts a macOS notification with the error.
- Return closes the overview into the selected workspace.

**The strip layout** (still experimental)

- `window shrink` and `window grow` change the focused window's column step by step: the whole
  width, half, then two, three or four windows stacked in it (#38).
- Columns and the windows in them can be resized with the mouse (#30, #293). The divider between
  two columns trades width between them (#306).
- A column takes the width of a window that keeps its own, such as System Settings, so no gap is
  left beside it (#328).
- Swaps, drops, and windows that close, float or leave slide as in the other layouts (#292, #294).
- Focusing a column scrolls only as far as it needs (#321), and a drag puts the window where the
  pointer is, also in a scrolled strip (#317).
- Beside another display, a window scrolling out goes no further than a quarter past the edge, so
  macOS no longer moves it onto that display (#35).
- With `workspaces.axis = "vertical"`, the overview shows the whole strip, and a sideways swipe
  scrolls it.

**Known issues:** a floating window dragged to another display stays on its old workspace (#305);
the modifier resize can't widen a strip's last column in view by its right edge (#303); in the
overview, a strip doesn't follow windows that change while it is open (#311); an unknown setting
of a command is ignored when `erwin` and the erwin in the background differ in version (#245).

## 0.9.0 (2026-12-08)

`prev` and `next` can reach past the workspace or the display, a config file that can't be read
says so in a macOS notification, and two fixes. Commands, the config file and the socket protocol
stay compatible: `--within` and `notifications.enabled` are new, and without `--within` every
command steps as before.

- `--within workspace|display|all` says how far `prev` and `next` reach (#238). `window focus
  next|prev` (default `workspace`) goes on with `display` past the last window to the next
  workspace of the display that has a window, which slides into view, and with `all` on across
  displays; empty workspaces are skipped. `workspace focus next|prev` and `window
  move-to-workspace next|prev` (default `display`) go on with `all` to the next display's
  workspaces, display after display, so a window can be stepped onto another display. With
  `focus.tabs = "within"` the walk crosses after the last tab, and `window focus
  next-tab|prev-tab` take `--within` too (#248).
- A config file that can't be read, at the start or on `config reload`, posts a macOS
  notification saying so; a click opens the file, and a fixed reload takes it away. Only when
  erwin runs as `Erwin.app`; macOS asks for the permission at the first one.
  `notifications.enabled = false` turns them off.
- `window move-to-workspace <n> --follow` to a workspace not on screen on another display no
  longer leaves a gap on the workspace the window left: its windows are tiled again (#242).
- With `focus.tabs = "within"`, a walk onto another workspace no longer selects a tab in a group
  whose window didn't get the focus (#244).
- The documentation moved onto the site, https://dhansmair.github.io/erwin/docs/, with a menu,
  search, and animations of the layouts and features.
- Known issues: an erwind older than its `erwin` ignores `--within` instead of refusing it
  (#245); `window move-to-workspace prev|next` counts from the workspace on screen, not the
  window's own as the docs say, which differ only when the focused window is parked (#246).

## 0.8.0 (2026-12-07)

The overview grows: live pictures, outlines that need no permission, workspaces on several
lines, windows on top of each other fanned out, and a card selected by pointing at it. Floated
windows can be sent to another workspace or display. Commands, the config file and the socket
protocol stay compatible: `overview.pictures` and `overview.wrap-at` are new, and a swipe down,
`overview hide` and `toggle` now close the overview into the card you pointed at.

- `overview.pictures` says what the overview shows of each window: `"still"` (the default), a
  picture taken as it opens; `"live"`, each window streamed while the overview is shown, so a
  video or a terminal's output moves in its card (#201); `"outlines"`, a box with the app's icon
  over the wallpaper, with no picture taken and no permission asked.
- Without the Screen Recording permission, the overview opens with outlines instead of failing,
  and asks for the permission once it has closed (#204). A window or wallpaper whose picture
  can't be taken, for one when the permission is taken away under a running erwind, shows its
  outline or the wallpaper's file instead of nothing (#219).
- `overview.wrap-at` (4 by default) puts a display's workspaces on several lines, shared out
  evenly, so each card stays large; 0 keeps them on one line. The border slides from one line to
  the next, and a sideways swipe in the overview goes round from the last workspace to the
  first.
- Windows on top of each other, in the `full` layout or a pile of floating windows, fan out in
  their card, the front one at the bottom left, instead of only the top one showing (#221). A
  card's windows are stacked as the real ones are (#228).
- A clear move of the pointer in the overview selects the card under it: the border and the lift
  follow, and a swipe down, `overview hide` or `toggle` close into it, while Esc goes back. A
  pointer merely resting where it was when the overview opened selects nothing.
- A card under the pointer is lifted only once the overview is fully shown, so the zoom no longer
  starts a little larger than the display.
- `window move-to-workspace` and `window move-to-display` take a floated window along, still
  floating, to where it floated (carried to the same place on another display), instead of
  refusing it (#128).
- Known issues: with live pictures, a parked window under an opaque parked one stands still
  (#217); outlines show the default wallpaper for an aerial one (#225).

## 0.7.0 (2026-12-06)

An overview of the workspaces, `window focus next`/`prev` through floated windows, floating
windows on the menu bar map, and a config file and editor ready on the first start. Commands,
the config file and the socket protocol stay compatible: `erwin overview`, `focus.floating`,
`gestures.overview`, `gestures.overview-distance`, `animations.overview` and the `[overview]`
section are new. `window focus next`/`prev` now stop at floated windows; set `focus.floating =
"skip"` for the old walk.

- `erwin overview show|hide|toggle` shows every display's workspaces side by side as cards, each
  with pictures of its windows in their slots, parked and floating ones included, over the
  wallpaper blurred a little. It opens by zooming out of the current workspace and closes by
  zooming into the one you pick: click a card, type its number, or press Esc or click beside
  the cards to go back. A sideways swipe or `workspace focus` moves between workspaces while it
  is shown. The pictures need the Screen Recording permission, for the same app as the
  Accessibility permission; `overview show` asks for it the first time. `[overview]` (`shrink`,
  `spread`, `blur`) and `animations.overview` set how it looks.
- With `gestures.overview = true`, a swipe up with `gestures.fingers` fingers shows the overview,
  following the fingers, and a swipe down hides it. It is off by default because Mission
  Control takes the same swipe up: give Mission Control four fingers or turn it off first. A
  swipe never asks for the Screen Recording permission.
- `erwin window focus next` and `prev` go to the floated windows of the workspace too, each in
  its place in the list, and bring a floated one to the front (#129). `focus.floating = "skip"`
  keeps the walk over tiled windows only. `master` focuses the first window when none is tiled
  instead of refusing. `window swap` still skips floated windows.
- The menu bar map shows floating windows, over the tiled ones and in their stacking order, so a
  `float` workspace's thumbnail is no longer empty (#197, a known issue of 0.6.0).
- erwind writes the sample config (`docs/erwin.toml`, every setting at its default with a
  comment) to `~/.config/erwin/erwin.toml` when it starts and finds no file there (#163), and
  `config edit` and Open config write it instead of an empty file. An existing file is never
  replaced, so after an update the sample is where to look for new settings.
- Open config, and `erwin config edit` without a terminal, with no `editor.command` set, run
  `$VISUAL` or `$EDITOR` in the terminal you seem to use (Ghostty, iTerm2, kitty, WezTerm or
  Alacritty) instead of always in Terminal, and an editor with windows of its own (`code`,
  `zed`, `subl`, …) as it is. Without either variable, the first installed of `nvim`, `hx`,
  `micro` and `kak` is used before the default text editor.
- Known issue: the overview's pictures are taken when it opens and don't change while it is
  shown (#201).

## 0.6.0 (2026-12-05)

Three new layouts: `float`, where erwin tiles no window, and `hstack` and `vstack`, every window
side by side or above each other. Commands and the config file stay compatible, with the new
names added to `layout set`, `layouts.cycle` and `layouts.default`; `layout ratio` now refuses
outside `tall`. A state file that names a new layout can't be read by an older erwind.

- `erwin layout set float`: each window stays where you put it, and a new window stays where its
  app opens it. The windows still belong to the workspace: they park with it and come back to
  where they were after a switch, a swipe, `tiling off` and `erwin restart`. Another layout tiles
  them again in list order, and a window you floated with `window float` stays floated. `window
  list` tags them `floated`, and `window swap`, `promote` and `demote` refuse while the focused
  window floats.
- `erwin layout set hstack` puts every window of the workspace side by side, `vstack` above each
  other, in list order. Dragging the edge or the gap between two windows resizes both, a window
  dropped on another slot takes it, and each stack keeps its own sizes, also across `erwin
  restart`. The hstack has no limit on its columns, so an app with a minimum width can run past
  the display's edge when there are many windows.
- None of the three is in the default `layouts.cycle`; add them there for `erwin layout next`.
- `erwin layout ratio` refuses in every layout but `tall`, with `<layout> has no master ratio`
  (#177). In `full` and `strip` it used to change `tall`'s ratio unseen and answer `ok`.
- Known issue: the menu bar map leaves floating windows out, so a `float` workspace's thumbnail
  is empty.
- Known issue: an older erwind reading a state file whose workspace uses `float`, `hstack` or
  `vstack` starts afresh. Go back with `erwin stop` from the newer build, then `erwin start` from
  the older one.

## 0.5.1 (2026-12-04)

Native tab groups follow what an app shows instead of the order of its notifications, a click on
the menu bar map switches to the workspace clicked on macOS 27 too, and a dropped window can slide
into its slot. Commands, the config file and the socket protocol stay compatible;
`animations.drop` is new.

- Tab changes are worked out from the windows an app lists, so new tabs in Finder on macOS 27 no
  longer take an extra slot (#153), Window › Move Tab to New Window tiles the moved tab as a new
  window and leaves the group in its slot (#151), and closing the shown tab of two leaves the
  other in its place (#157).
- A window its app no longer lists gives up its slot and keeps its place in the list, as the
  windows of a hidden app do: a window on another Space, or a hidden tab taken for a window of its
  own. So a wrong guess about tabs costs a reshuffle, not an empty slot. `erwin window list` shows
  such a window as `unlisted`.
- A dropped window can slide into its slot instead of jumping there, with the windows around it
  sliding too, also onto another display and with the modifier. It is off by default: set
  `animations.drop` to how long the slide takes, in milliseconds (for example 250).
- Dragging a window over another display, the windows there slide aside to make room, and back
  when it leaves, as they do over its own display (#170). They used to jump.
- A click on a thumbnail of the menu bar map switches to that workspace on macOS 27, where every
  click went to workspace 2 (#152): macOS 27 reports each click on a menu bar item at the item's
  middle, so the map now reads where the pointer is.
- The thumbnail under the pointer gets a blue border, and the thumbnails sit closer together, so
  the map is a little narrower.
- The map keeps its width when focus moves to a display of another shape: every thumbnail is
  16:10 now, where it took the focused display's shape before.
- The suggested key bindings (`docs/keybindings.md`, the README) use Command as the modifier, and
  `next-tab`/`prev-tab` on Cmd+J/K walk windows and tabs alike.
- Known issue: Merge All Windows is seen only when the group is next focused from another window;
  until then the merged window keeps an empty slot (#160).
- Known issue: `erwin restart` into another install can move a window to the other display's
  workspace (#127).

## 0.5.0 (2026-11-29)

tyler is now called erwin, and native tab groups tile as one window. The commands and the config
file's settings stay as they were, under the new name; the files, the app and the Homebrew tap
move.

**Moving from tyler.** Nothing reads the old names, so it takes a few steps once:

1. `tyler stop`, with the old build, so its windows go back.
2. `tccutil reset Accessibility io.github.dhansmair.tyler`, then remove tyler: `brew uninstall
   tyler` and `brew untap dhansmair/tyler`, or delete `~/Applications/Tyler.app` and the binaries
   in `~/.local/bin`.
3. Install erwin: `brew install dhansmair/tap/erwin` (the tap is now
   [dhansmair/homebrew-tap](https://github.com/dhansmair/homebrew-tap)), or from source.
4. Move the config: `~/.config/tyler/tyler.toml` is now `~/.config/erwin/erwin.toml`. The socket,
   log and state files are in `~/.erwin/`; `~/.tyler/` can go.
5. `TYLER_SOCKET` and `TYLER_CONFIG` are now `ERWIN_SOCKET` and `ERWIN_CONFIG`.
6. Point key bindings at `erwin`, then `erwin start` and turn on `Erwin.app` under Accessibility.

The rest:

- The commands are `erwin` and `erwind`, the app is `Erwin.app` (bundle ID
  `io.github.dhansmair.erwin`), and the repository is
  [dhansmair/erwin](https://github.com/dhansmair/erwin).
- A native tab group (Ghostty, Finder, TextEdit, Terminal) tiles as one window: its hidden tabs
  take no slot, selecting a tab no longer swaps slots, and moving the group moves all its tabs.
- `window focus next-tab` and `prev-tab` show the next or previous tab of the focused group, and
  go on to the next or previous window past its last or first tab.
- `focus.tabs = "within"` makes `window focus next` and `prev` walk tabs too; `"skip"`, the
  default, goes window to window.
- Closing the focused window focuses the window that takes its place in the list, instead of
  leaving the pick to the app.
- Known issue: `erwin restart` into another install can move a window to the other display's
  workspace (#127).
- Known issue: after Window › Move Tab to New Window, the moved-out tab keeps the group's slot,
  and the tabs left behind move to a new slot after it (#151).
- Known issue: on macOS 27 with two displays, clicking any map thumbnail switches to workspace 2
  (#152). `erwin workspace focus <n>` and its key bindings are unaffected.

## 0.4.0 (2026-11-08)

Floated windows and the windows of a hidden app keep their workspace and their place in it.
Commands, the config file and the socket protocol stay compatible, but floated windows behave
differently: they no longer show on every workspace.

- A floated window belongs to its workspace. Switching away or swiping parks it with the tiled
  windows, and it comes back where you left it. It no longer keeps the focus when its workspace
  leaves the screen.
- `window float off` puts a window back where it was in the list, instead of last.
- A workspace that comes back gives the focus to the window that had it last, floated ones
  included, so a floated window is no longer buried behind a tiled one.
- Focusing a parked floated window, for example with Cmd-Tab, brings its workspace into view.
- A floated window dragged onto another display joins that display's current workspace, still
  floating, and `workspace move-to-display` takes a workspace's floated windows along.
- `window swap`, `window promote` and `window demote` change nothing while a floated window has
  the focus.
- A floated window keeps its strip size.
- The windows of a hidden app (Cmd-H) give up their slots but keep their workspace and their place
  in the list, and go back there when the app is shown again.
- Going back to 0.3.0 with `erwin restart` can leave a floated window parked off screen: run
  `erwin stop` from 0.4.0 first.
- Known issue: `erwin restart` into another install (another build of `Erwin.app`) can move a
  window to the other display's workspace (#127).

## 0.3.0 (2026-11-01)

Focus and new windows that stay on the display in use. Commands, the config file and the socket
protocol stay compatible.

- `erwin logs` shows `erwind`'s log and follows it, also across `erwin restart`.
- Choosing a layout briefly shows its name in the middle of the display. `layouts.notice = false`
  turns this off.
- A new window opens on the current workspace of the focused display, wherever macOS or the app
  first put it.
- The focused display follows the pointer: with `mouse.focus-follows` on, resting on an empty
  workspace focuses its display.
- Closing a window or quitting an app no longer switches to a parked workspace, and the focus stays
  on that display while it has windows left.
- With an app's windows on two displays, focusing one no longer slides the other display to the
  app's parked window.
- A window moved to another display lands in its slot, instead of staying tiled in the lists but
  floating on screen.
- After a burst of new windows, `erwin window close` closes the right window and keeps working.
- From macOS 15 on, a gap between windows shows the same resize cursor as a window's own edge.

## 0.2.1 (2026-10-30)

Fixes, and a Homebrew formula for each release.

- A window that can't be resized, such as a popup or a reminder, floats instead of being tiled.
- `erwin restart` while a display is unplugged keeps that display's workspaces, instead of merging
  them into the last workspace of the display that's left.
- `~/.erwin/erwin.log.1` keeps the previous run's log.
- Homebrew: each release from now on also gets a formula that stays at it,
  `brew install dhansmair/tap/erwin@<version>`.

## 0.2.0 (2026-10-25)

An easier install.

- Homebrew: `brew install --HEAD dhansmair/tap/erwin` from the tap
  [dhansmair/homebrew-tap](https://github.com/dhansmair/homebrew-tap).
- `erwind` runs as `Erwin.app`, with an Accessibility permission of its own instead of the
  terminal's. `erwin start` copies it into `~/Applications`, where Spotlight finds it, and launches
  it; opening Erwin from Spotlight starts `erwind` too. Started that way, `erwind` opens
  `~/.erwin/erwin.log` itself.
- Without a code-signing identity the app is signed ad hoc, and macOS asks for the permission again
  after every update: `erwin restart` onto a new build puts every window back, removes the old
  entry in System Settings, and once the permission is given the windows go back to their
  workspaces. `make install SIGN_ID=<identity>` keeps the permission across updates.
- A second `erwind` started while one runs quits without touching the running one's log.
- A floated window slides toward the middle of its display, and back when it is tiled again.
- Fixes after a display change or a wake: windows are placed only once the screen is unlocked, a
  window isn't forgotten because a move failed while the screen was locked, and windows missed
  while the displays settled are found.

## 0.1.0 (2026-10-21)

The first alpha release.

- Tiling in the style of xmonad: each workspace is an ordered list of windows, laid out by `tall`
  (a main window on the left, the rest stacked on the right), `grid` (columns two windows high) or
  `full`. `strip`, a scrolling row of
  columns, is experimental.
- Workspaces side by side in a row on each display, switched with a horizontal slide, a three-finger
  trackpad swipe, Cmd-Tab or the menu bar.
- Several displays, each with its own row of workspaces; displays that come and go are followed.
- Mouse: resizing tiled windows moves the layout with them; dragging a window onto another swaps
  them, also across displays; Option-drag anywhere in a window moves or resizes it; optional focus
  follows mouse.
- Menu bar items: the workspace numbers as text, and a map of every workspace with its windows.
- The `erwin` command-line client for every action, its commands grouped by what they act on
  (`erwin window focus next`, `erwin workspace focus 2`), for binding to keys with skhd,
  Karabiner-Elements or Raycast.
- A config file (`~/.config/erwin/erwin.toml`) for gaps, workspaces, displays, app assignments,
  gestures, the mouse and the menu bar, applied with `erwin config reload`. `erwin config get` and
  `erwin config set` read and change one setting by its name in the file, `set` until erwind
  stops.
- `erwin restart` keeps every window where it is; `erwin stop` puts every window back.
