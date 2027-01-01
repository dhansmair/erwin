# Strip layout: current state

> **Experimental.** The strip layout is built, unit tested and merged into `main`, and has been
> tried on real windows. Its design isn't settled yet, several edge
> cases aren't handled, and some behaviour hasn't been checked against real windows. Expect it to
> change. The other layouts don't depend on it.

This file describes the strip as it is now; its checks against real windows are the `STRIP-` rows
of `testing-catalogue.md`. Its bugs, the edge cases it doesn't handle and its open design questions
are GitHub issues labelled `strip` (`gh issue list --label strip`). Keep this file current when the
strip changes.

## What it is

A niri-like layout. A workspace's windows form one long row of columns, left to right in list
order, and the display shows a view of that row: as many whole columns as fit. Focusing a window
out of view scrolls the row, and so does a 3-finger swipe. It's `LayoutKind.strip`, shown as `↔`
in the menu bar, and `erwin layout next` cycles tall → full → strip.

## Behaviour

### Sizes and columns

A column is a **run of the list**: each window holds the `ColumnID` of its column
(`StripLayoutState`), and consecutive windows with the same ID share it, top to bottom in list
order. A window without one is a half column of its own. A column's width and the heights of
its rows belong to its ID: half the view wide and `1/n` of its height each unless changed. Widths
are in thousandths of the view (`StripColumns.viewWidth = 1000`), from a tenth to the whole view.

`erwin window shrink` and `grow` act on the focused window's column, one step per press:

| Column | `shrink` | `grow` |
|---|---|---|
| wider than half | half | 1 window: full if narrower, else refused; several: lets the bottom window out |
| half, n < 4 windows | pulls in the next column's top window | 1 window: full; several: lets the bottom window out |
| half, 4 windows | refused: at most 4 | lets the bottom window out |
| narrower than half, n < 4 windows | pulls in the next column's top window | half |
| narrower than half, 4 windows | refused: at most 4 | half |

- New windows are half columns, so two windows look exactly like `tall` at 50% (the frames are
  equal to the point, gaps included).
- `shrink` pulls in the next column's top window whatever its width; in the last column it is
  refused. `grow` lets out the bottom window even when it is the focused one, as a half column
  right after; the window's old width isn't remembered. The focused window keeps its place in the
  list.
- Both are refused on a workspace in another layout, and print the focused window's place
  (`half, 2nd of 3 in its column`; a width other than half or full as a percentage, `70%`).
- **The shape belongs to the slots**: `window swap` trades the two windows' column IDs, so the
  windows move through the columns and the columns stay. A window dragged to another slot gets
  there by a swap with each window on the way: it takes the shape of the slot it is dropped on,
  a whole column or a row of one, and the windows it passes each move up one slot.
- A window joining the list (a new one, one coming back, a drop from another display) lands
  **after the column** it would fall into, never inside it (`StripLayout.insertionIndex`), unless
  it already holds that column's ID (a window arriving late after a restart). In other layouts it
  goes right after the focused window, and inside a column splits it.
- Closing, minimizing or moving a window away makes its column one shorter. A window moved to
  another workspace arrives as a column of its own, as wide as its column was.
  Hidden and floated windows keep their ID and come back into their column; if it is full by
  then, the window starts the next column, as the packing holds at most 4 (`StripColumns`). A lone
  window that changes width while a hidden one shares its ID takes a fresh ID, so the hidden one
  doesn't come back into a column that changed without it.
- Parts of a column can end up apart with the same ID (a window put inside it in another layout,
  a hidden window left apart by `grow`). `shrink` gives the part after the
  window it pulls in an ID of its own, so one step never pulls in more than one window.
- The columns are kept in every layout and survive `erwin restart`, widths and heights included.
  A state file from before free widths keeps its full columns; one from before columns keeps
  `full` windows, and its quarter pairs come back as half columns.

### Resizing with the mouse

- `StripLayout.state(after:)` follows a column's side edges, which set its width (either edge:
  where the column starts is the view's business), and the dividers between its windows, through
  a one-column `ColumnLayout`, as `tall` follows them. A change of a point or less is no resize.
- The edge between two columns both wholly in view is their divider: the pair keeps its width
  between them, as `tall`'s columns do, neither narrower than a tenth. `ResizedWindow.view` says
  which view the drag was in, so the layout can tell which edge moved (the one whose opposite
  stayed) and whether the column beside it is in view. Without the trade, a divider drag left two
  columns that filled the view adding up to more than it, and focusing the right one scrolled the
  left away. The first column's left edge, and the edge next to a column out of view, change
  their column alone.
- Edge drags, the modifier resize and gap drags all go through it, as in the other layouts. The
  modifier takes the edge toward a column in view, so in the strip it always moves a divider.
- While the edges move, the view stays; a column pushed past the right edge parks
  (`DragController.follow` moves toward `restingPlacements`). When the resize ends, the view fits
  the focused window (`Workspace.endResize`).

### The view

- The view is stored as an anchor at a column edge (`Workspace.view`, a `ViewAnchor`): `.start`, its
  left edge where a window's column starts, or `.end`, its right edge where it ends. Not in points,
  so it survives gap, display and Dock changes, and in thousandths fitting stays exact. An end that
  lies where a column starts is named as that start, so each view has one name. The workspace owns
  it and asks the layout through `ScrollingLayout` (`restingViews`, `fittedView`, `scrollTarget`);
  only the strip scrolls. Other layouts leave the view alone, and switching to the strip fits it to
  the focused window.
- After every change (focus, insert, remove, swap, shrink, grow), the view shows the focused
  window's column whole (`StripColumns.fitted`), moving the least distance: a column on the left
  starts the view, one on the right ends it, and a column cut by the other edge shows the part that
  fits. With half columns that always leaves two whole ones in view. The view is kept
  within the strip's ends (`StripColumns.clamped`), so it never shows empty space before the first
  column or after the last.
- The columns follow each other without gaps, so with columns that don't add up to one view (a
  full column after a half one, 600 and 600) one of them is cut, hanging off the display's edge.
  Before, the view always started at a column, so a column focused on the right started it and
  the one before it left the view altogether.
- A column is as wide as its windows allow (`StripLayoutState.columns(of:)` with `[TiledWindow]`):
  its width as set, bounded by the widest `minWidth` and the narrowest `maxWidth` of its windows,
  learned from where placements land (`TiledWindow`, `design.md`). Everything that reads
  a column's width for placing (frames, views, scrolls, a resize's old width) reads the bounded
  one, and so do `shrink` and `grow`: their ladder is over the width shown, and a width step that
  the windows' limits would leave unseen is skipped for the next one (`StripLayoutState.Shown`).
  They and a resize change the width as set; nothing asks a window to try a width again.
- When a window leaves (it closes, floats, hides or is sent away), the edge the view is anchored
  at stays (`StripLayout.view(_:whenLeaving:of:state:)`, asked while the window is still listed):
  a view ending at a column that goes ends at the column before, so the windows on its left close
  the gap; one starting at it starts at the column after, so those on the right do. A column with
  another window left keeps the view.
- The same rule holds for a resize: the edge the view is anchored at stays, so in a view ending at
  a column, dragging that column's right edge (at the display's edge) narrows it from the left,
  as a drag of the left edge of the first column in a view starting at it narrows it from the
  right. The modifier takes the edge toward the cut column there, which follows the pointer.
- A swipe settles at column starts, the strip's end, and the view it began at when that ends at
  a column (`StripColumns.restingViews`; the layout marks which resting view is the current one).
- The view survives `erwin restart`: `SavedState` writes a view that ends at a column as
  `viewEnd`, a field of its own, so an older erwind reads the file and fits the view itself.

### Windows out of view

- Windows out of view **park at the right edge** of the display, like the windows of other
  workspaces, because macOS won't take a window further off screen. A window counts as in view
  when any of its frame is on the visible area (`DisplayInfo.shows`), unless it reaches more than
  a quarter of its width past an edge with a neighbouring display (`NeighbourEdge`): further, macOS
  pulls it back or hands it to that display and cuts it to that display's height, so it parks
  instead.
- A column wholly out of view lies wholly off the area, also with an outer gap wider than the inner
  one (`StripGeometry.left(ofColumnAt:width:)`).
- They stay on their workspace even when the parked frame lies mostly on a display to the right.
- They don't move when you switch workspaces (only windows in view slide), and `erwin tiling off`
  brings them back to where they were before erwind moved them.

### Scrolling

- `window focus`, `window swap`, `window shrink` and `grow`, and a click or cmd-tab on a window out of view
  **slide** the strip to the new view, through the retile every layout uses
  (`Transition(retiling:to:on:duration:)`, which runs a `ScrollPlan`). A swap and a step take
  `animations.swap`, a focus a slide's time.
- A swap with the next or previous window stops at the ends of the strip: the other end is out of view,
  so going round scrolled the whole strip.
- A swap keeps the view where it is; the windows move through it. It scrolls only when the
  focused window would leave the view.
- Windows in view at both ends change size along the way. One whose size differs by a point (the
  two halves of the view) keeps one size.
- Windows coming in from the right start where they are parked, sized for their slot already. Windows leaving on the left stop
  at the edge (1 point visible, or a 56-point strip beside a left Dock), then park.
- At an edge with a neighbouring display, a window moves with the others only until a quarter
  of its width is past the edge (`NeighbourEdge`). One leaving then parks at once; one coming in
  waits where it is parked (at the other edge, if the display parks there) and appears a quarter
  past, then slides in. Further on, macOS would pull it back or hand it to the other display.
  This holds for a swipe as well.
- Windows out of view at both ends of a scroll stay parked.
- A window closing, floating or sent to another workspace leaves a gap the others close over
  `animations.retile`, one out of view sliding in from where it is parked.
- The focus event a scroll causes doesn't interrupt it.

### Swiping

- On workspaces one above the other (`workspaces.axis = "vertical"`), a sideways swipe scrolls
  the strip and a swipe up or down switches workspaces. The rest of this section is the
  horizontal axis.
- On a strip workspace, the 3-finger swipe **scrolls the strip and never switches workspaces**,
  even when every window fits. Leaving a strip workspace takes
  `erwin workspace focus`. On an empty strip the swipe has nothing to scroll, so it does nothing
  at all (#40).
- When the swipe begins, the views it can rest at are worked out (`ViewScroll`). The windows follow
  the fingers along the scroll between the two views the position lies between.
- On release, `Snap` picks a view: the nearest one, or the next one for a flick. If the focused
  window left the view, the nearest window in view gets focus.
- A swipe that hasn't left its first view moves nothing. At the strip's ends the content just
  stops.
- A command in the middle of a swipe puts the windows back where they were.

## Code map

| Piece | Where |
|---|---|
| `StripLayoutState` (the column IDs, widths and row heights, `shrink`, `grow`, the list hooks, `Codable`), `ColumnID`, `ColumnChange`, `ColumnPlace` | `Sources/ErwinCore/Layouts/Strip/` |
| `StripLayout` (a `ScrollingLayout`; `state(after:)` follows a resize) | `Sources/ErwinCore/Layouts/Strip/StripLayout.swift` |
| `StripColumns` (packing, fit, end clamp, snap points), `StripGeometry` | `Sources/ErwinCore/Layouts/Strip/StripColumns.swift` |
| `ScrollingLayout`, `LayoutStates.strip`, `LayoutKind.strip` | `Sources/ErwinCore/Layouts/Layout.swift` |
| `Workspace.update(_:_:)` (changing a layout's state, then refitting), `adopt` (a window arriving from another workspace) | `Sources/ErwinCore/Workspaces/Workspace.swift` |
| The view of any scrolling layout (`scrolls`, `refitView`, `scroll(to:)`, `views`); `ViewAnchor` | `Sources/ErwinCore/Workspaces/Workspace+View.swift`, `ViewAnchor.swift` |
| `arrangement`, `placements` (in view only), `offView` | `Sources/ErwinCore/Workspaces/Workspace.swift` |
| `restingPlacements` (parking what is out of view) | `Sources/ErwinCore/Placement/Workspace+Parking.swift` |
| `ScrollPlan` (the windows' moves between two arrangements), the retile built on it | `Sources/ErwinCore/Motion/ScrollPlan.swift`, `Transition+Retile.swift` |
| `ViewScroll` (a swipe: views, positions, segments) | `Sources/ErwinCore/Motion/ViewScroll.swift` |
| `DisplayInfo.shows(_:)` (the in-view rule) | `Sources/ErwinCore/Displays/DisplayInfo.swift` |
| The view in the state file | `Sources/ErwinCore/Lifecycle/SavedState.swift` |
| `erwin window shrink`, `grow` | `Sources/ErwinServer/Layouts/LayoutController.swift` |
| `SwipeTarget.view`, where a swipe along the view puts the windows and where it settles (`SwipeSession`) | `Sources/ErwinCore/Swipe/SwipeSession.swift` |
| How a swipe begins and settles; the swipe in progress and its pacing | `Sources/ErwinServer/Swipe/SwipeController.swift`, `Swipe.swift`, `WindowManager+Swipe.swift` |
| Scrolling when a command or a focus change moves the view | `Sources/ErwinServer/Tiling/TilingController.swift`, `Workspaces/WorkspaceController.swift` |
| Tests | `Layouts/Strip/` (`StripColumnsTests`, `StripLayoutTests`, `StripLayoutStateTests`), `WorkspaceTests+View`, `ScrollPlanTests`, `ViewScrollTests`, `SwipeSessionTests` (ErwinCore); `StripScenarios`, `StripSwipeScenarios`, `StripResizeScenarios` (ErwinScenarioTests) |
