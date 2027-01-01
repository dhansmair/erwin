---
title: Concepts
weight: 80
---

# Concepts

erwin arranges windows on displays. Each display holds a row of workspaces, each workspace holds an ordered list of windows, and a layout turns that list into window positions.

## Display

A physical screen: the built-in screen of a laptop or an external display. Displays are numbered: the main display (the one with the menu bar) is 1, the others follow from left to right, then from top to bottom. Each display has its own row of workspaces and tiles its own windows.

Commands act on the *focused display*: the display of the focused window, or the one a command or a rest of the pointer last went to. See [Several displays](features.md#several-displays).

## Workspace

A set of windows with its own tiling list, layout and master ratio. A display has four workspaces by default (`workspaces.count` in the [config file](configuration.md)), side by side in a row (or one above the other, with `workspaces.axis = "vertical"`: the order and every command are the same). A workspace can have a name, shown instead of its number at a switch and in the overview (`workspaces.<n>.name`). Workspace numbers are shared by all displays and run from left to right: with four each, the main display has 1 to 4 and a second display 5 to 8. Every tiled window belongs to exactly one workspace.

Exactly one workspace per display is on screen. Switching to another one (`erwin workspace focus`, a [swipe](features.md#swiping-between-workspaces), a click in the menu bar) slides its windows into view: going to the next workspace, the current windows leave to the left and the next ones come in from the right.

The windows of the workspaces that aren't on screen are *parked*: moved just past the edge of the display, at their own height, with only a one-point column visible. They are still open, and Cmd-Tab still lists them. Focusing a parked window, for example with Cmd-Tab, switches to its workspace.

## Window

erwin sorts every window into one of three kinds:

- **Tiled** windows belong to a workspace and are placed by its layout. Normal app windows are tiled.
- **Floated** windows are ones you took out of tiling with `erwin window float`. They stay on their workspace, without a slot: erwin leaves them where you put them, after moving a floated window a little out of its slot so it is plain to see that it floats.
- **Never-tiled** windows are dialogs, sheets, panels and other special windows, and windows that can't be resized and have no full screen button (a reminder popup, Calculator). erwin leaves them alone, and `window float off` can't tile them.

A floated window keeps its place in its workspace's list, so tiling it again puts it back where it was. It is parked with its workspace and comes back with it, to where it was when the workspace left the screen; dragged onto another display, it joins that display's current workspace, still floating, and sent with `window move-to-workspace` or `window move-to-display` it goes on floating there. Never-tiled windows belong to no workspace, so they stay visible whichever workspace is on screen. Minimized windows and windows in native fullscreen leave the tiling list. A floated one floats again when it comes back, on the current workspace. When they come back, they are tiled on the current workspace. The windows of a hidden app (Cmd-H) give up their slots but keep their place: when the app is shown again, each goes back to its workspace and its place in the list, and if one of them takes the focus, its workspace comes into view. So does a window its app no longer lists: a window on another Space, or the hidden tab of a tab group (below) that erwin took for a window of its own. When the app lists it again, it takes its slot again; no slot stays empty for a window that isn't shown.

A native tab group (Ghostty, Finder, TextEdit, Terminal) is one window to erwin, the tab you see: it takes one slot, and selecting, opening or closing a tab keeps that slot. Commands act on the tab shown, so they move the whole group; `window close` closes that tab, as the close button does. A tab moved to a window of its own (Window › Move Tab to New Window) is tiled as a new window, and a window merged into a group (Window › Merge All Windows) gives up its slot.

New windows are tiled on the current workspace of the focused display, wherever they first appear, right after the focused window (in `tall`, never in the master section: a window opened while a master has the focus goes to the top of the stack), unless the [config file](configuration.md) assigns their app to another workspace ([`apps.<app>.workspace`](features.md#app-assignments)).

## Tiling list

Each workspace keeps its tiled windows in an ordered list. The first window is the *master*. A window's position in the list is its *slot* (1 is the master). Every window has a next and a previous window, and both wrap around at the ends of the list. `erwin window focus` moves the focus along the list, floated windows included in their place, and `erwin window swap` reorders the tiled windows.

## Layout

A layout turns the tiling list into window frames, within the display's visible area (the screen without the menu bar and the Dock). Each workspace has its own layout (`erwin layout set`): `tall` (the master section on the left, the others stacked on the right), `grid` (columns two windows high), `full` (every window fills the area), `hstack` (every window side by side), `vstack` (every window above the next), `float` (no window is tiled: each stays where you put it) the experimental `strip` (a row of columns that scrolls) or the experimental `pages` (pages of up to four windows, one shown at a time). The *master section* of `tall` is the first windows of the list, stacked in the left column: the master alone, unless `erwin window promote` moves more windows there. The *master ratio* is the master column's share of the width in `tall` (`erwin layout ratio`). *Gaps* are the space between neighbouring windows and around them. See [Layouts](layouts.md).
