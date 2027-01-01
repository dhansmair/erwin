---
title: Configuration
weight: 50
---

# Configuration

erwin reads its settings from `~/.config/erwin/erwin.toml` when it starts. Set `ERWIN_CONFIG` to use another file. When the file is missing, erwin writes the sample there as it starts (see below). The file is still optional: every setting has a default, so you can delete what you don't change. When you save the file, erwin applies it at once, without a restart; `erwin config reload` reads it again by hand. To try a setting without editing the file, `erwin config set gaps.inner 8` changes it until erwin stops or the file is reloaded, and `erwin config get gaps.inner` shows it; see [config set](commands.md#config-set).

That sample is [`erwin.toml`](https://github.com/dhansmair/erwin/blob/main/docs/erwin.toml): every setting at its default and a comment each. erwin never replaces a file that is there, so after an update it is where to look for new settings. The example below changes a few settings; the table after it lists them all.

```toml
# ~/.config/erwin/erwin.toml

[gaps]
inner = 8    # between neighbouring windows
outer = 12   # between the windows and the edge of the screen

[mouse]
follow-interval = 16   # milliseconds between steps of the layout following a drag
focus-follows = true   # the window the pointer rests on gets the focus
focus-delay = 100      # milliseconds the pointer rests before that
modifier = "option"    # drag anywhere in a window with this held to move it, right-drag to resize
gap-resize = true      # drag the gap between two windows to move the divider

[layouts]
cycle = ["tall", "full", "strip"]   # what `erwin layout next` goes through, in order
default = "full"                    # the layout new workspaces start with

[workspaces]
count = 6    # workspaces per display

[displays.1]
workspaces = [1, 2, 3, 4]   # the main display's workspaces

[displays.2]
workspaces = [5, 6, 7, 8]   # the second display's

[gestures]
workspaces = "swipe-4"   # four fingers move between workspaces
overview = "swipe-3"     # three fingers up show the overview, down hide it
swipe-distance = 0.3     # trackpad widths to swipe a whole workspace across

[indicators.text]
enabled = false   # show only the map in the menu bar

[apps.Firefox]
workspace = 3        # new Firefox windows open on workspace 3
icon = "\uf269"      # a Nerd Font glyph instead of the app's icon on the map

[apps."com.mitchellh.ghostty"]   # an app can also be named by its bundle ID
workspace = 2
icon = "terminal"                # or an SF Symbol
```

| Setting | Meaning | Default |
| --- | --- | --- |
| `gaps.inner` | Space between neighbouring tiled windows | `0` |
| `gaps.outer` | Space between the tiled windows and the edge of the display's visible area | `0` |
| `mouse.follow-interval` | Least time between two steps of following the mouse (a window resized by its edge, a gap dragged, a window moved or resized with the modifier), in milliseconds (0 to 1000) | `16` |
| `mouse.focus-follows` | Whether the window or empty workspace the pointer rests on gets the focus (`true` or `false`, see [Focus follows mouse](features.md#focus-follows-mouse)) | `false` |
| `mouse.focus-delay` | How long the pointer rests on a window or empty workspace before it gets the focus, in milliseconds (0 to 1000) | `100` |
| `mouse.modifier` | The keys that, held while dragging anywhere in a window, move it (left button) or resize it (right): `"none"`, or names from `ctrl`, `option`, `cmd` and `shift` joined by `+` (see [Moving and resizing with the modifier](features.md#moving-and-resizing-with-the-modifier)) | `"option"` |
| `mouse.gap-resize` | Whether dragging the gap between two tiled windows moves the divider between them (`true` or `false`, see [Resizing with the mouse](features.md#resizing-with-the-mouse)); needs `gaps.inner` | `true` |
| `focus.tabs` | Whether `erwin window focus next` and `prev` walk the tabs of a native tab group (`"within"`, as `next-tab` and `prev-tab` do) or go from window to window (`"skip"`) | `"skip"` |
| `focus.floating` | Whether `erwin window focus next` and `prev` also go to the floated windows of the workspace, each in its place in the list (`"within"`), or only from tiled window to tiled window (`"skip"`). The windows of a hidden app are always skipped. In the `float` layout every window counts alike, whatever this says | `"within"` |
| `layouts.cycle` | The layouts `erwin layout next` and the menu go through, in order: a list of `"tall"`, `"grid"`, `"full"`, `"hstack"`, `"vstack"`, `"float"`, `"strip"` and `"pages"`, each at most once. Any layout can still be set by name | `["tall", "grid", "full"]` |
| `layouts.notice` | Whether choosing a layout (an `erwin layout set` or `next`, or the menu) briefly shows its name in the middle of the display | `true` |
| `layouts.default` | The layout every workspace starts with: `"tall"`, `"grid"`, `"full"`, `"hstack"`, `"vstack"`, `"float"`, `"strip"` or `"pages"`. Workspaces that already exist keep theirs on `erwin config reload` and `erwin restart`; only new ones (from a larger `workspaces.count`, a new display) start with the new default. `erwin stop` and `erwin start` apply it everywhere | `"tall"` |
| `layouts.pages.rows` | In the experimental [`pages` layout](layouts.md#pages--experimental), how many windows that open stack up in a column before the next column takes one (1 to 4) | `2` |
| `layouts.pages.max-columns` | In the `pages` layout, how many columns a page has at most (2 or 3) | `2` |
| `layouts.pages.min-columns` | In the `pages` layout, how many columns a page has at least (1 to 3), as far as it has windows. With 1, a page may be one stack; a second window still opens beside the first. Where it is more than `max-columns`, that one counts. Changing any of the three rearranges only pages with too many or too few columns | `2` |
| `workspaces.count` | How many workspaces each display has (1 to 10) | `4` |
| `workspaces.notice` | Whether each switch to another workspace (a command, a swipe, focusing a window on another workspace; not in the overview, which shows it already, nor when only the focus moves to another display) briefly shows "Workspace 3", or the workspace's name, in the middle of the display. It helps where nothing on screen moves, as between two empty workspaces | `false` |
| `workspaces.axis` | How a display's workspaces lie: `"horizontal"`, side by side, or `"vertical"`, one above the other. The order and every command are the same either way. macOS won't let windows leave through the top or bottom of a display, so on the vertical axis the windows jump, and with `slides.mode = "pictures"` pictures of them slide up or down over the display meanwhile. A swipe up or down switches workspaces then, the overview's swipe needs other fingers (`gestures.overview`), and a sideways swipe only scrolls a strip or turns pages (see [Swiping](features.md#swiping-between-workspaces)) | `"horizontal"` |
| `workspaces.<n>.name` | What workspace `<n>` (1 to 99) is called on screen instead of its number: one line of at most 30 characters, emoji included; `""` is the number | none |
| `displays.<n>.workspaces` | The numbers of display `<n>`'s workspaces (1 to 99, at most 10 per display) | `count` each, numbered on from the previous display |
| `gestures.workspaces` | The trackpad swipe that moves between workspaces (see below). Without a direction it runs along the workspaces: sideways, or up and down on [vertical workspaces](features.md#swiping-between-workspaces) | `"swipe-3"` |
| `gestures.scroll` | The swipe that scrolls a workspace in the [`strip` layout](layouts.md#strip--experimental) and turns the pages of one in the [`pages` layout](layouts.md#pages--experimental). Without a direction it is sideways. Where it is also `gestures.workspaces`' swipe, it does that there and switches workspaces elsewhere | `"swipe-3"` |
| `gestures.overview` | The swipe that shows the [overview](commands.md#overview) and hides it: up (or left) shows it, down (or right) hides it. Without a direction it is up and down. It can't be a swipe that `gestures.workspaces` or `gestures.scroll` also takes, after their directions are filled in. Without the Screen Recording permission, the swipe shows outlines and asks for it, as `overview show` does. macOS's Mission Control takes a swipe up too: see [Overview of the workspaces](features.md#overview-of-the-workspaces) | `"off"` |
| `gestures.swipe-distance` | How far your fingers travel to swipe a whole workspace across, in trackpad widths for a sideways swipe and trackpad heights for a swipe up or down on [vertical workspaces](features.md#swiping-between-workspaces) (0.1 to 1.0): lower is more sensitive | `0.3` |
| `gestures.overview-distance` | How far your fingers travel to open or close the overview the whole way, in trackpad heights (widths for a sideways swipe; 0.1 to 1.0); past half of it, it opens or closes when they lift, and a quick flick does it from anywhere | `0.25` |
| `animations.swap` | How long [`erwin window swap`](commands.md#window-swap), `move`, `promote` and `demote`, and in the `strip` and `pages` layouts [`shrink` and `grow`](commands.md#window-shrink-window-grow), take to move the windows to their new places, in milliseconds (0 to 1000); 0 moves them at once | `250` |
| `animations.drag-preview` | How long the preview of a [drag](features.md#moving-windows-by-dragging) takes to move a window to where a drop would put it, on the dragged window's own display or on another one, in milliseconds (0 to 1000); 0 moves it at once | `200` |
| `animations.retile` | How long the windows that stay on a workspace take to slide into their new slots when one leaves it (sent to another workspace, closed, minimized, floated, its app quit), how long a window takes to move out of its slot when floated and back into it when tiled again, and how long a window sent to the workspace on screen on another display takes to travel there while the windows there make room, in milliseconds (0 to 1000); 0 moves them at once. A window sent to or from a `strip` workspace on another display still moves at once | `250` |
| `animations.drop` | How long the windows take to move into their slots when you drop a [dragged](features.md#moving-windows-by-dragging) window, the dropped window included, changing size on the way, in milliseconds (0 to 1000); 0 moves them at once. A drop that ends a resize, and one that scrolls a `strip` workspace or moves a window into or out of its view, always moves them at once. Until they are there, a new drag or a press with the modifier isn't taken up | `0` |
| `animations.overview` | How long the overview of the workspaces takes to open out of the current workspace and to close into the one you choose, in milliseconds (0 to 1000); 0 shows and hides it at once | `300` |
| `overview.shrink` | The share of its size each window keeps in the overview, shrunk around its own middle so the windows of a workspace stand apart (0.5 to 1.0); windows on top of each other fan out instead | `0.85` |
| `overview.spread` | How far each window moves away from the middle of its workspace in the overview: 1.0 leaves it in place, up to 1.5. A window never leaves its workspace's miniature | `1.1` |
| `overview.blur` | How much the wallpaper behind the overview is blurred, in points (0 to 30); 0 leaves it sharp | `2.0` |
| `overview.pictures` | What the overview shows of each window: `"still"`, the picture taken as it opens; `"outlines"`, an outline with its app's icon, which needs no permission (erwin doesn't ask for it then); or `"live"`, the window as it is, moving while the overview is shown (a video plays, a terminal's output scrolls). Live pictures stream every window shown, which costs a share of a core and shows macOS's screen sharing item in the menu bar while the overview is open. An app that stops drawing while its window is covered (Ghostty does, browsers don't) can stand still in the card of a workspace that isn't in view: its parked window may lie under another's at the edge of the display | `"still"` |
| `overview.wrap-at` | The most workspaces on one line of the overview (1 to 12): a display with more has its workspaces on as few lines as fit, shared out as evenly as they go, the shorter lines on top (with 4: five workspaces lie as 2 and 3, ten as 3, 3 and 4). 0 keeps them on one line. No effect with `workspaces.axis = "vertical"`, where the overview shows one column | `4` |
| `overview.column-length` | With `workspaces.axis = "vertical"`, how many workspaces the overview's column shows (1 to 12), sized so that many fit; a display with more scrolls its column to follow the border | `3` |
| `slides.mode` | How a switch to another workspace slides: `"windows"`, the windows themselves slide; `"pictures"`, pictures of them slide over the display while the windows jump to where they end up under it, smooth with many windows or a slow app, and on a display with another beside it, where the windows themselves can't slide. Pictures need the Screen Recording permission: the first switch asks for it, and once it is granted `erwin restart` turns them on; until then the windows slide. A swipe between workspaces, sideways or up and down, moves the pictures too. Moving a window to another workspace and following it always slides the windows | `"windows"` |
| `slides.scale` | With `slides.mode = "pictures"`, the size the workspace you leave shrinks to as it slides out, and the one you go to grows from as it slides in (0.5 to 1.0); 1.0 keeps their size. The windows themselves always keep theirs | `0.9` |
| `indicators.text.enabled` | Whether the menu bar shows the workspace numbers (`1 [2] 3 4  ▥`) | `true` |
| `indicators.map.enabled` | Whether the menu bar shows the map of the workspaces | `true` |
| `indicators.map.show-icons` | Whether the map shows each window's app icon | `true` |
| `indicators.map.icon-font` | The font of glyph icons set by `apps.<app>.icon` (family or PostScript name) | `"Symbols Nerd Font"` |
| `editor.command` | What the menu's Open config and [`erwin config edit`](commands.md#config-edit) outside a terminal run, with the config file's path appended: a shell command such as `"open -na Ghostty --args -e nvim"` (run by `/bin/sh`, so give a full path if a program isn't found). Empty runs `$VISUAL` or `$EDITOR`, read from your login shell if `erwind` doesn't have them: an editor with its own windows (`code`, `zed`, `subl`, …) as it is, a terminal editor in [your terminal](commands.md#config-edit). Without either, the first of `nvim`, `hx`, `micro` and `kak` that is installed, and else the default text editor | `""` |
| `log.level` | What erwin writes to `~/.erwin/erwin.log`: `"error"`, `"warning"` (what you should know, such as an app it gave up on), `"info"` (each decision: a focus, a press with the modifier passed on to the app, a dropped notification) or `"debug"` (every step, such as each rest of the pointer). See [Troubleshooting](troubleshooting.md#where-to-look) | `"warning"` |
| `notifications.enabled` | Whether erwin posts a macOS notification when something fails that you would otherwise not see, a config file it can't read, at the start, on a save or on [`erwin config reload`](commands.md#config-reload), or a command that failed from a hotkey, and at each start what it took over from before ("Restored 4 workspaces, 11 windows"). Only when erwin runs as `Erwin.app`; macOS asks for the permission at the first one (see [Troubleshooting](troubleshooting.md#notifications)) | `true` |
| `apps.<app>.workspace` | The number of the workspace that new windows of `<app>` open on | none |
| `apps.<app>.icon` | An SF Symbol's name, or one glyph, that the map shows on `<app>`'s windows instead of its icon | none |

Gaps are whole numbers in points, the unit macOS uses for window positions (on a Retina display, one point is two pixels).

Workspace numbers are shared by all displays: each number belongs to one display. Each `[displays.<n>]` table holds the settings of one display, by display number (1 is the main display, the one with the menu bar). Without a list of `workspaces`, a display gets `workspaces.count` workspaces, numbered on from the previous display: with the default of 4, the main display has 1 to 4 and a second display 5 to 8. With one, it gets those, and a display without one gets `workspaces.count` workspaces numbered after the highest listed one. A display's workspaces are always in number order. Workspaces of a display that isn't connected wait on the main display's row, and go back when it is.

Changing `workspaces.count` or a display's `workspaces` takes effect as soon as you save the file. New workspaces are added in number order. When you remove workspaces, their windows move to the last workspace of their display, after the windows already there; if the workspace on screen was removed, the new last one comes into view.

Each `[workspaces.<n>]` table holds the settings of one workspace, by its number. Its `name` is shown in place of the number when you switch to the workspace (with `workspaces.notice`) and in the overview. Commands, the overview's number keys, `apps.<app>.workspace` and the menu bar items keep using the number.

```toml
[workspaces.1]
name = "Mail"

[workspaces.2]
name = "🌐"
```

Each `[apps.<app>]` table holds the settings of one app; it lists only what it sets. Name the app as the `APP` column of `erwin window list` shows it, or by its bundle ID (`osascript -e 'id of app "Firefox"'` prints it); both ignore case. Quote names with spaces or dots: `[apps."Google Chrome"]`, `[apps."org.mozilla.firefox"]`. Where an app has a table by bundle ID and one by name, a setting in the bundle ID's table wins.

`workspace` sends the app's new windows to a workspace: one of the shared numbers above (1 to 99); if any display lists its `workspaces`, it must be one of those. An assignment applies once, when a window is tiled for the first time; see [App assignments](features.md#app-assignments). Changing it affects windows opened after the save, not the ones already open.

`icon` gives the app an SF Symbol or a Nerd Font glyph on the map instead of its icon; see [Menu bar items](features.md#menu-bar-items) for how to write them.

`gestures.workspaces`, `gestures.scroll` and `gestures.overview` each name the trackpad swipe that does it: `"swipe-3"` or `"swipe-4"`, three or four fingers, in the direction that action takes without one; `"swipe-3-horizontal"`, `"swipe-3-vertical"` and the same with 4 give the direction; a list such as `["swipe-4", "swipe-3-horizontal"]` takes each of them; and `"off"` takes none. A direction that doesn't match the workspaces works too: with `scroll = "swipe-3-vertical"` on side-by-side workspaces, a swipe up scrolls a strip as a swipe left would, while the sideways swipe goes on switching workspaces. Fingers going up count as going left, towards the next; for the overview, up or left shows it. Swipes with fingers no setting names are left to macOS.

`mouse.follow-interval` trades smoothness for keeping up with slow apps; see [Resizing with the mouse](features.md#resizing-with-the-mouse).

The file is [TOML](https://toml.io). erwin reads the parts of TOML its settings need: tables, keys, numbers, strings, booleans and comments. Unknown settings are errors, so a typo doesn't go unnoticed. If the file has an error when erwin starts, it prints the error and starts with the defaults; fix the file and save it again.
