---
title: Layouts
weight: 40
---

# Layouts

A layout turns a workspace's [tiling list](concepts.md#tiling-list) into window frames, within the
display's visible area (the screen without the menu bar and the Dock). Each workspace has its own
layout: `erwin layout set` sets it by name, and `erwin layout next` goes to the next layout of
`layouts.cycle` in the [config file](configuration.md) (by default `tall`, `grid`, then `full`: `hstack`, `vstack`,
`float` and the experimental `strip` and `pages` are left out unless you add them). From a layout the cycle doesn't list,
`layout next` goes to the cycle's first. The menu bar shows the current layout's symbol, and its
menu follows the cycle too. Choosing a layout also shows its name briefly in the middle of the display
(`layouts.notice = false` turns that off). A new workspace starts in `layouts.default` (`tall` unless you change
it); workspaces that already exist keep their layout across `erwin config reload` and `erwin restart`.

## tall (`▥`)

{{< layout-demo tall >}}

The master (the first window in the list) fills the left column, and the other windows are stacked
in the right column. One window fills the area; two sit side by side; three give one on the left
and two on the right.

The left column can hold more than one window: `erwin window promote` moves the focused window
from the stack into the *master section*, below the windows already there, and `erwin window
demote` moves it back to the top of the stack (see [window promote](commands.md#window-promote-window-demote)). With
every window promoted, there is one column. New windows always open in the stack.

The *master ratio* is the master column's share of the width, 0.5 to start with and between 0.1 and
0.9. Each workspace has its own: `erwin layout ratio +0.05` widens the master column, and dragging
the edge between the columns with the mouse sets it too. Dragging the edge between two stacked
windows, in either column, sets their heights; see [Resizing with the mouse](features.md#resizing-with-the-mouse).

## grid (`▦`)

{{< layout-demo grid >}}

Columns of windows, two high. Up to three windows the grid looks like `tall`; four take the
corners, and more windows add columns, up to four. After that each column holds three windows, then
four, and so on. The list fills the columns from the left, each from the top. When the windows
don't fill every column, the first column holds fewer, so with an odd number of windows the master
has the first column to itself:

| Windows | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 |
|---|---|---|---|---|---|---|---|---|---|
| Windows per column | 1 | 1, 1 | 1, 2 | 2, 2 | 1, 2, 2 | 2, 2, 2 | 1, 2, 2, 2 | 2, 2, 2, 2 | 3, 3, 3 |

The columns start equally wide and the windows in a column equally high. Dragging the edge between
two columns, or between two windows of a column, with the mouse sets their sizes; see [Resizing
with the mouse](features.md#resizing-with-the-mouse). The grid keeps these sizes apart from
`tall`'s, so switching between the two doesn't carry a drag over. The grid has no master ratio:
`erwin layout ratio` says so and changes nothing.

Up to three windows the grid looks like `tall`, so `layout next` from `tall` seems to do nothing
there. Leave it out of `layouts.cycle` if you don't want that step: `cycle = ["tall", "full"]`.

## full (`▢`)

{{< layout-demo full >}}

Every window fills the whole area, stacked one behind the other; the focused one is in front. `erwin
window focus next` brings the next one forward. Dragging a window's edges doesn't change the layout
(the window snaps back), and dragging one window onto another never moves it, since they all share one
place.

## hstack (`⫼`)

{{< layout-demo hstack >}}

Every window side by side, in list order from left to right, each as high as the area. One window
fills the area; two sit side by side as in `tall`, but a third adds a column instead of going under
the second.

The columns start equally wide. Dragging the edge or the gap between two windows with the mouse sets
their widths, and the other windows keep theirs; see [Resizing with the
mouse](features.md#resizing-with-the-mouse). The top and bottom edges snap back. The hstack keeps
these sizes apart from every other layout's. It has no master ratio: `erwin layout ratio` says so
and changes nothing, and `window promote` and `demote` have nothing to work on.

## vstack (`☰`)

{{< layout-demo vstack >}}

Every window above the next, in list order from top to bottom, each as wide as the area: an hstack
turned on its side. Dragging the edge or the gap between two windows sets their heights; the left
and right edges snap back. Its sizes are its own, apart from the hstack's.

## float (`◇`)

{{< layout-demo float >}}

No window is tiled: each one floats where you put it, as a window you float with
`erwin window float` does, and erwin leaves it where you move or resize it. A new window stays
where its app opens it. The windows still belong to the workspace: they park with it when you
switch away and come back to where they were, after an `erwin restart` too. Choosing another layout tiles them again in list
order; a window you floated yourself keeps floating.

`erwin window focus next` and `prev` go through the list, windows you floated yourself included, and bring each window forward. `window
swap`, `window promote`, `window demote` and `layout ratio` have nothing to work on, and `erwin`
says so. Dragging a window moves only that window, by its title bar or with the modifier, and with
the modifier it resizes freely too. The [menu bar map](features.md#menu-bar-items) leaves floating windows out,
so a float workspace shows empty there.

## strip (`↔`, experimental)

{{< layout-demo strip >}}

> **Experimental.** The strip works and is used daily, but its design isn't settled, some cases
> aren't handled, and it may change in any release.

The windows form one long row of columns without gaps that scrolls left and right, as in niri or
PaperWM. The display shows a view of the row, so a column can be partly in view: a `full` window
after a `half` one shows its first half at the right edge, and when you focus the last window, a
`half` one after a `full` one, the `full` one shows its second half at the left edge. Windows wholly out of
view wait parked at the edge of the display, like the windows of other workspaces. At an edge with
another display beside it, a partly visible window is parked too, so it never reaches onto that
display.

- **Columns.** A window opens as a column of its own, half the width and the full height, so two
  windows look like `tall`. `erwin window shrink` and `erwin window grow` change the focused
  window's column one step at a time: from the whole area to half the width, then two, three or
  four windows stacked in the column, equally high until you change their heights with the mouse (see
  [window shrink](commands.md#window-shrink-window-grow)). Other layouts ignore the columns but
  keep them.
- **Resizing with the mouse.** Drag the edge between two columns in view, or the gap between them,
  to move the divider: one gets wider and the other narrower, so two columns that fill the display
  keep filling it. Neither gets narrower than a tenth of the area, nor narrower or wider than a
  window in it allows: the divider stops there. Any other side edge makes its
  column any width from a tenth of the area to all of it; the columns after it move along, and those
  pushed past the edge wait parked. Drag the edge between two windows of a column to change their
  heights. See [Resizing with the mouse](features.md#resizing-with-the-mouse).
- **Windows with a fixed width.** Some windows keep a width of their own whatever they are asked
  for: System Settings has one width, and other apps a smallest or largest one. Their column takes
  that width, so the next column follows it without a gap. erwin learns the width the first time
  the window refuses its column's, so the columns after it move once. The width you set stays
  set, and comes back once the column holds a window that allows it. A few points off, as a
  terminal rounds its width to whole characters, don't count. `window grow` and `shrink` skip a step
  that wouldn't change what you see: `grow` on a window that can't get wider lets a window out
  of its column or says it is as wide as it gets, and `shrink` on one that can't get narrower
  pulls in the next window. Dragging a divider
  with the mouse stops at the window's width.
- **Scrolling.** Focusing a window out of view (`erwin window focus`, a click, Cmd-Tab) shows its
  whole column, scrolling just far enough: a column on the right ends up at the right edge, one on
  the left at the left edge, and the column beyond it shows the part that fits. The strip never scrolls past its first or last column. `erwin window swap`,
  `shrink` and `grow` scroll too, when they need to.
- **Swiping.** On a strip workspace a sideways swipe scrolls the strip, and never switches
  workspaces: use `erwin workspace focus` to leave it, or give scrolling its own swipe
  (`gestures.scroll`, see [Configuration](configuration.md)). With workspaces one above the other
  (`workspaces.axis = "vertical"`), a swipe up or down switches workspaces instead, and the sideways
  swipe only scrolls. When you lift your fingers, the strip settles
  on the nearest whole column; a flick goes on to the next one.
- **In the overview.** With workspaces one above the other, the [overview](commands.md#overview)
  shows the whole strip, out to the sides of the display, with the view marked by its border, and a
  sideways swipe scrolls it there too.

What the strip doesn't handle yet is in the
[issues labelled `strip`](https://github.com/dhansmair/erwin/issues?q=is%3Aissue%20is%3Aopen%20label%3Astrip).

## pages (`◫`, experimental)

{{< layout-demo pages >}}

> **Experimental.** The pages are new, parts are still missing, and they may change in any release.

The windows lie on pages as wide as the display, and the display always shows one whole page. Up
to four windows share a page, in two columns of up to two; the next one starts a page of its own.
The windows of the other pages wait parked at the edge of the display, like the windows of other
workspaces.

- **Opening.** A new window opens below the focused one, or beside it while the page has one
  column. A column that gets too high passes a window on to one with room, on the left first. On
  a full page nothing moves: the window opens on a page of its own, right after it.
- **Closing.** Closing a window you just opened puts the page back as it was before. Otherwise the
  other windows stay in their columns, and a column left empty closes, or takes a window from the
  other one so that the page keeps two columns (`min-columns`). Windows never move from one page to another to fill a gap. The
  focus stays on the page while it has windows, and goes to the page before when its last one closes.
- **Coming back.** A window you float, send to another workspace or hide with its app takes its
  old place on its page when it is tiled, sent back or shown again, with the sizes the page had. If the
  page changed meanwhile, the window joins it where it comes in the list.
- **Turning pages.** Focusing a window on another page (`erwin window focus`, a click, Cmd-Tab)
  turns to that page. A sideways swipe turns a page too and never switches workspaces. `erwin
  workspace focus` leaves the workspace, or give turning pages a swipe of its own
  (`gestures.scroll`, see [Configuration](configuration.md)). With workspaces one above the other
  (`workspaces.axis = "vertical"`) the two don't compete: a swipe up or down switches workspaces
  and a sideways one turns pages, so that setting goes well with this layout.
- **Choosing what shares a page.** `erwin window grow` gives the focused window more room, until it
  has a page to itself. `erwin window shrink` brings the next window to it, from the next page too
  ([commands](commands.md#in-pages)). `erwin window move left` and `right` take the focused window
  to the next column, or past the page's edge to the next page, and `erwin window swap` along the
  list ([commands](commands.md#window-move)). The opposite command takes each of them back.
- **Resizing with the mouse.** Drag the edge or the gap between two columns, or between two
  windows of a column. Each page has its own sizes, and its outer edges don't move.
- **Windows that can't be narrow.** A window wider than its column covers part of the one beside
  it, and nothing else moves.
- **From another layout.** The windows fill pages in the order of the list, as if opened one after
  the other. Going to another layout and back does the same, so the pages and their sizes start
  anew. `erwin restart` keeps them.

`rows`, `max-columns` and `min-columns` in the `[layouts.pages]` table of the
[config file](configuration.md) set how many windows a page takes, and whether it may be one stack.

## Gaps

*Gaps* are the space between neighbouring windows (`gaps.inner`) and between the windows and the
edge of the area (`gaps.outer`), in points. They are the same in every layout and on every
workspace, and come from the [config file](configuration.md).
