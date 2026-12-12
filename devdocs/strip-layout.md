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
order. A window without one is a half column of its own. A column is half the view wide, or the
whole view for a single window marked full; its windows are `1/n` of its height each.

`erwin window shrink` and `grow` act on the focused window's column, one step per press:

| Column | `shrink` | `grow` |
|---|---|---|
| full, 1 window | half | refused: already full |
| half, 1 window | pulls in the next column's top window | full |
| half, n < 4 windows | pulls in the next column's top window | lets the bottom window out |
| half, 4 windows | refused: at most 4 | lets the bottom window out |

- New windows are half columns, so two windows look exactly like `tall` at 50% (the frames are
  equal to the point, gaps included).
- `shrink` pulls in the next column's top window whatever its width; in the last column it is
  refused. `grow` lets out the bottom window even when it is the focused one, as a half column
  right after; the window's old width isn't remembered. The focused window keeps its place in the
  list.
- Both are refused on a workspace in another layout, and print the focused window's place
  (`half, 2nd of 3 in its column`).
- **The shape belongs to the slots**: `window swap` trades the two windows' column IDs, so the
  windows move through the columns and the columns stay.
- A window joining the list (a new one, one coming back, a drop) lands **after the column** it
  would fall into, never inside it (`StripLayout.insertionIndex`), unless it already holds that
  column's ID (a window arriving late after a restart). In other layouts it goes right after the
  focused window, and inside a column splits it.
- Closing, minimizing or moving a window away makes its column one shorter. A window moved to
  another workspace arrives as a column of its own: full if it was a full column, else half.
  Hidden and floated windows keep their ID and come back into their column; if it is full by
  then, the window starts the next column, as the packing holds at most 4 (`StripColumns`).
- Parts of a column can end up apart with the same ID (a window put inside it in another layout,
  a window dragged away, a hidden window left apart by `grow`). `shrink` gives the part after the
  window it pulls in an ID of its own, so one step never pulls in more than one window.
- The columns are kept in every layout and survive `erwin restart`. A state file from before
  keeps `full` windows; its quarter pairs come back as half columns.

### The view

- The view is stored as the first window of its leftmost column (`Workspace.firstVisible`), not
  in points, so it survives gap, display and Dock changes. The workspace owns it and asks the
  layout through `ScrollingLayout` (`restingViews`, `fittedView`, `scrollTarget`); only the strip
  scrolls. Other layouts leave the view alone, and switching to the strip fits it to the focused
  window.
- After every change (focus, insert, remove, swap, shrink, grow), the view moves the least distance that
  shows the focused window's column whole. It never shows empty space past the strip's end when
  one more column on the left would fit.
- The columns follow each other without gaps, and the view always starts at a column boundary.
  If the next column doesn't fit (a full column after a half one), the view shows the part of it
  that fits, hanging off the display's edge.
- The view survives `erwin restart`.

### Windows out of view

- Windows out of view **park at the right edge** of the display, like the windows of other
  workspaces, because macOS won't take a window further off screen. A window counts as in view
  when any of its frame is on the visible area (`DisplayInfo.shows`), unless it reaches past an
  edge with a neighbouring display: it would reach onto that display, where macOS may cut it to
  that display's height, so it parks instead.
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
- A swap keeps the view where it is; the windows move through it. It scrolls only when the
  focused window would leave the view.
- Windows in view at both ends change size along the way. One whose size differs by a point (the
  two halves of the view) keeps one size.
- Windows coming in from the right start where they are parked, sized for their slot already. Windows leaving on the left stop
  at the edge (1 point visible, or a 56-point strip beside a left Dock), then park.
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
| `StripLayoutState` (the column IDs, `shrink`, `grow`, the list hooks, `Codable`), `ColumnID`, `ColumnChange`, `ColumnPlace` | `Sources/ErwinCore/Layouts/Strip/` |
| `StripLayout` (a `ScrollingLayout`) | `Sources/ErwinCore/Layouts/Strip/StripLayout.swift` |
| `StripColumns` (packing, fit, end clamp, snap points), `StripGeometry` | `Sources/ErwinCore/Layouts/Strip/StripColumns.swift` |
| `ScrollingLayout`, `LayoutStates.strip`, `LayoutKind.strip` | `Sources/ErwinCore/Layouts/Layout.swift` |
| `Workspace.update(_:_:)` (changing a layout's state, then refitting), `adopt` (a window arriving from another workspace) | `Sources/ErwinCore/Workspaces/Workspace.swift` |
| The view of any scrolling layout (`scrolls`, `refitView`, `scroll(toFirstVisible:)`, `views`) | `Sources/ErwinCore/Workspaces/Workspace+View.swift` |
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
| Tests | `Layouts/Strip/` (`StripColumnsTests`, `StripLayoutTests`, `StripLayoutStateTests`), `WorkspaceTests+View`, `ScrollPlanTests`, `ViewScrollTests`, `SwipeSessionTests` (ErwinCore); `StripScenarios`, `StripSwipeScenarios` (ErwinScenarioTests) |
