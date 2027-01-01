# Design decisions

The decisions that shape erwin, each with its reason. What macOS was measured to do is in
`macos-behaviour.md`; the strip layout's design is in `strip-layout.md`. Add a decision here when
it is made, and change it here when it changes.

## Scope

- **xmonad-style tiling.** Each workspace is an ordered list of windows: a clear prev and next, and
  a main window (the first). Layouts only decide where each slot goes, so a new layout is a new
  type, not a new model.
- **Workspaces side by side in a row**, one row per display. Moving between them slides
  and snaps.
- **Server plus CLI.** `erwind` owns all window state; `erwin` sends one command and prints the
  reply. **No hotkeys in erwind**: skhd, Karabiner-Elements or Raycast bind keys to `erwin`
  commands, so erwind needs no keyboard access and users keep their key tool.
- **Windows move through the Accessibility API only.** No scripting additions, so SIP stays on.
  Private calls are kept to two small places: `_AXUIElementGetWindow` reads a window's ID, and
  `SetsCursorInBackground` is part of the resize cursor over a gap (#16). No new private call is
  added: where public API can't tell two cases apart, erwind works from what it can see (tab
  groups tell a hidden tab from a window on another Space by tab counts, not by the window
  server's Space; `macos-behaviour.md`, Native tabs). The price: erwind can't hide a window or move
  it across Spaces, and every move is one AX call per window.

## Architecture

- **The target architecture** (an input, intent, update, effects loop over a pure core, desired
  frames reconciled with what macOS reports, ErwinCore's bounded contexts) is in
  `architecture.md`. Chosen over classic MVC because the "view" is other apps' windows, which
  erwin can only ask to move and which answer back.
- **Design principles** (feature slices, one owner per piece of state, deciding apart from doing,
  dependencies pointing one way) are in `CLAUDE.md`; this section records the decisions taken
  under them.
- **A target for the running program, folders for the domain.** Logging, the paths of erwin's
  files and the version are in `ErwinRuntime`, which `ErwinCore` doesn't depend on: the compiler
  keeps the pure core from logging or touching files, the rule worth a target. Windows, displays
  and geometry are the domain's shared vocabulary and live in `ErwinCore` as its bottom context,
  kept apart by a SwiftLint rule like the contexts above them. They were once a `ErwinFoundation`
  target holding both, which no target used without `ErwinCore`, under a name that said neither.
- **Thin executables.** Logic lives in libraries; everything that touches macOS (AX, NSScreen,
  event taps, timers) sits behind a protocol so tests use fakes. `ErwinPlatform` is the only
  untested layer and stays thin.
- **One actor owns the state.** `WindowManager` is `@MainActor`. GCD is used only in `IPCServer`
  (blocking socket I/O), for `erwind`'s signal sources and in `AppWriteQueue`;
  `IPCServer.runBlocking` is the single bridge into async code. Its cost: anything that blocks the
  main thread (an AX call to a busy app, up to the 1 s messaging timeout) also stalls every `erwin`
  command.
- **The steps of a slide, swipe or move don't wait for the apps.** `setPosition` and
  `setFrameStep` hand each step to a serial queue per app (each `AppConnection`'s `AppWriteQueue`), which
  writes only the newest step of each window: the windows of a frame move side by side, a slow app skips frames instead of
  holding up the others, and the main thread stays free for input. Everything else (a full
  `setFrame`, focusing, reads) stays on the main thread, and a `setFrame` first waits for the
  window's app's queue, so a final placement always lands after the last step.
- **The window system talks to each app through a connection of its own.** `MacWindowSystem`
  knows every app: which run, attaching and retrying, which window is in which app, and the
  focused window across them. An `AppConnection` knows one app: its windows, reading them, its
  notifications, its step queue, moving, focusing and closing, and whether it answers. It reports
  to a closure and never learns about workspaces, layouts or other apps. Before, one 400-line
  class joined six helpers by process ID, and following one app meant joining them in your head.
- **Accessibility and `NSWorkspace` sit behind dumb seams.** `AXClient` and `WorkspaceClient`
  forward one to one to the C Accessibility API and to `NSWorkspace`, with no erwin logic, so
  everything above them (`AXBridge` included) is unit tested against `FakeAXClient`, a small AX
  emulator, and `FakeWorkspaceClient`. The window system holds `any AXClient`, an existential on
  the path of every step: each call is a round trip to an app that takes milliseconds, so the
  dispatch is noise.
- **Types are named after their responsibility, not their technology.** Only the lowest layer,
  whose responsibility is a technology, is named after it (`AXBridge`, `AXClient`). A port's real
  implementation is `Mac<Port>` and its fake `Fake<Port>`; the ports are in `ErwinServer/Ports/`,
  and ErwinPlatform has a folder per port. "Backend" said nothing about what was behind it.
- **One place moves and focuses windows** (`WindowMover`). It remembers what moving needs: each
  window's frame before erwind first moved it, the windows on their way to another display, and
  the focus events that are erwind's own echo. A window the user grabs with the modifier goes
  through it too (`carry`), but isn't remembered as erwind's move, so `stop` doesn't undo the
  user's own drag. The rest of the per-window state (`WindowBookkeeping`) stays with the manager,
  which forgets a closed window in both at once.
- **IPC:** one newline-delimited JSON request and one response per connection over a Unix socket,
  `~/.erwin/erwin.sock` (`ERWIN_SOCKET` overrides it). A server that can't decode a request answers
  that it is probably older than the client.
- **Commands are defined once**, in the command table in `ErwinClient/CommandLineParser.swift`, which
  builds the usage text and the parsing; a test checks that the command reference (`site/content/docs/commands.md`) has a heading for each.
  Commands are grouped by what they act on, `erwin <noun> <verb>` (`window focus next`,
  `workspace move-to-display 2`): the first word is the thing that changes, so where a new command
  goes isn't a judgement call, and `erwin window` alone can list what a window can do. Commands
  about erwind itself (`start`, `stop`, `restart`, `status`, `ping`) and the global `tiling` mode
  stay at the top; reading and changing settings is `config get|set|reload|edit`. One spelling per action, no aliases, with one exception: a noun alone runs its main verb where it has one people reach for, and only `config` has one (`erwin config` edits the file, the config's most common use). Every other noun alone names its verbs. The CLI and wire format say
  `master` (the xmonad word); Swift code says `main`
  (SwiftLint's `inclusive_language`).
- **The animation has a clock.** `Animator` is a struct with an injected `Clock` (the test seam):
  250 ms, frames on an 8 ms grid, progress from elapsed time, so a slow app makes a slide coarser
  but not longer. A snap is an animation with zero steps.
- **Each animation other than the slide has its own duration** in `[animations]` (`swap`,
  `drag-preview`, `retile`, `drop`), carried by its `Transition` or effect; 0 makes it a snap through the same code, with no "animations on" switch.
  A swap runs as a slide (a command mid-swap jumps it to its end). A swapped window changes size
  along the way, in step with its position: resizing only at the ends (shrink, move, grow) looked
  odd. A resize makes the app lay out again (18–23 ms a write), so these steps go through the
  per-app queues like a slide's moves (`setFrameStep`): a slow app skips frames instead of holding
  up the main thread, and the 250 ms default leaves enough frames to look smooth.
- **A window leaving re-tiles the others with an animation, a window arriving doesn't.** When
  the sync after a window event finds that the focused workspace only lost windows, the others
  go from the slots they had before the sync to their new ones as in a swap (`animations.retile`).
  They start from those slots, not from the frames macOS reported: those lag behind the events,
  and a window leaving mid-animation would start the next one from a frame on the way. A window
  arriving has no slot to come from, so the others jump, and in a scrolling layout the view
  moves, so they jump there too.
- **Slide, swipe and drag are one state** (`Interaction`): they never happen at the same time. A
  command that arrives mid-slide first jumps to the slide's end; one that arrives mid-swipe or
  mid-drag puts the windows back.
- **One type per file, and tests that mirror the sources.** Each type is in a file named after
  it, and its tests in `<Type>Tests.swift` or `<Type>Tests+<Aspect>.swift` at the mirrored path,
  so a type and its tests are found by file name alone, by people and agents, and small files
  conflict less when two agents work at once. The folder, not a shared file, groups a family of
  types; a private helper type is nested in its user, so it stays private. Scenario tests are
  named after the behaviour instead, in the folder of their feature (see Testing). SwiftLint and
  `devtools/check-test-paths` keep it so.

## Terminology

*Display* is a physical screen. *Workspace* is one page of a display's row (`WorkspaceRow`), with
its own list, layout and ratio. *Stack* means only the windows beside the main window in `tall`.
*Monitor* isn't used (except for AppKit's event monitor API), and *space* is avoided (macOS
Spaces). `site/content/docs/concepts.md` defines the user-facing terms.

## Tiling

- **A workspace is one list of windows, each with its flags.** `Workspace.members` is every window
  of the workspace in order; a flag (`MemberFlags`) keeps a member out of the layout without taking
  it off the list. `windows` is the members without a flag, kept in step inside `Workspace`, so the
  layouts and each frame of a slide read a plain array. A workspace *holds* a window (`holds`,
  `DisplayRows.location(holding:)`: the window list, parking, a restart) or *tiles* it (`tiles`,
  `location(of:)`: slots, focus, the commands). Two lists kept beside each other, as first built,
  left each reader to pick one, and several picked the wrong one. A flagged window keeps its place
  and its layout state, so clearing the flag restores the layout exactly; a swap or a drop around it
  leaves it where it is. It parks and comes back with its workspace like the others. The flags are
  `hidden` and `floating`; minimized and native fullscreen are meant to be flags too, so they keep
  their place in the same way.
- **The `float` layout places no windows, and its windows float without the `floating` flag.**
  `FloatLayout` gives no frames (`Layout.placesWindows` is `false`), and `Workspace.isFloating`
  counts every window of such a workspace as floating, so the floated windows' machinery parks
  them and brings them back: where each was is remembered as its workspace leaves, it waits
  beside that, and comes back there. The windows stay in `windows`, unflagged, so choosing
  another layout tiles them in the order they had, and a window the user floated keeps its flag.
  Floating every window with the flag instead, when the layout is chosen, would lose which
  windows the user had floated and would need new windows floated too.
- **A hidden app's windows are flagged `hidden`.** Hiding takes all of an app's windows at once,
  across workspaces, so Cmd-H has to be reversible: a place in the list moves with its workspace and
  can't drift, which a place remembered beside the list couldn't promise. Unlike a minimized window,
  it returns to its own workspace. A hidden window is parked with its workspace, nobody seeing it
  move (`SlidePlan.park(unseen:)`), so it doesn't show over another workspace when it comes back.
  Focus treats a hidden window as on no list: an app's focus comes before macOS says it is shown
  (`macos-behaviour.md`), and the window is better left to arrive parked and slide in with its
  workspace. erwind hears of a hide from `NSWorkspace`, not Accessibility: an app need not answer,
  and a refused AX registration would refuse the whole app. The app's tracked windows own the
  state (`TrackedWindows.isHidden`), and all of them change in one event (`updatedTogether`), as
  macOS reports it: one reconcile goes straight to the new layout, where one per window would move
  the windows through each layout in between.
- **New windows tile.** Dialogs and sheets float; `window float` switches any window. A new window
  joins the workspace the user is on, unless its app is assigned to one: macOS or the app picks
  where it appears, often on another display, and erwin can't choose before that, so it moves the
  window. Windows an app restores at launch can't be told apart and join too; windows open when
  erwind starts keep their display, and so does a window opening under the pointer, as a tab torn
  off a browser, whose window appears only after the button comes up. A new window goes after the
  focused one; windows present at startup are ordered left to right. What is a
  dialog comes from the subrole and the title bar together: a window with a full screen button
  is a document; one without a close or minimize button isn't, nor is one without full screen
  whose size can't be set (a popup). The subrole alone misleads both ways, and so does a missing
  full screen button alone, since some documents only zoom (`macos-behaviour.md`, Window kinds).
- **A window moved back takes the place it left.** A workspace remembers where each tiled window
  sent away from it was (`Departures`), as if it had left a placeholder in the list, and a window
  moved back by command takes it; otherwise it goes in after the focused window, as a new one
  does. Moved there and back, a window ends where it started: after the focused window, it
  crept one place further back on every round trip, since the window focused once it left is
  the one after it. The placeholders sit between the windows there now, each after the window
  it came after, so windows joining, swaps and layout changes need no bookkeeping. Remembering
  a window's two neighbours went wrong once two windows were away at once. A window that left
  `tall`'s master section comes back into it, and the section grows back, whatever the layout
  meanwhile, as leaving it shrank it whatever the layout. A placeholder goes when its window is
  in the list again, however it came back; a closed window is forgotten as a placeholder and as
  the window one comes after, with the rest erwind forgets of a closed window (a window id can
  be used again); a tab shown in a window's place takes over both. Not kept across a restart;
  an unplugged display's workspaces move whole, so their windows keep their places.
- **Tiling reacts to commands and to windows appearing, disappearing or becoming un/tileable**
  (minimized, fullscreen), not to every move. A move by hand is handled as a mouse resize or a
  move by drag, otherwise the window snaps back on release.
- **Only regular apps** (`activationPolicy == .regular`) and windows on the current Space are
  tracked; native fullscreen windows are left alone.
- **`tiling off`** brings every parked window back and keeps the current workspace's list, so
  `tiling on` restores its order.
- **Restore on exit.** SIGINT and SIGTERM put every window erwind moved back to its *original
  frame*: the frame just before erwind first moved it. Windows erwind never moved are left alone. A
  crash or `kill -9` skips this. The next erwind carries on from the state file, original frames
  included; a window parked that the file doesn't name it tiles, and remembers its original frame
  pulled sideways into view (`Parking.isParked`, `Parking.pulledIn`),
  so `stop` and `tiling off` don't send them back to the parking spot.
- **Layouts** implement `Layout`: a pure function from the workspace's windows (in list order),
  the layout's own `State`, the area and `LayoutGaps` to frames, and from a mouse resize to a new
  state. Each layout's state has a type of its own (`TallLayoutState`, `GridLayoutState`, ...),
  and a workspace keeps all of them in `LayoutStates`, one field per layout, so a layout's state
  survives switching away and back. A closed struct rather than a dictionary: every layout lives
  in this repository, and the compiler asks for the field when a layout is added.
  `LayoutKind.bound` binds each layout to its field with a key path: the one switch that
  dispatches. Each layout lives in a folder of its own under `Sources/ErwinCore/Layouts/`.
- **State kept per window** (the strip's columns) is keyed by `WindowID` and implements
  `LayoutState`'s hooks: `remove(_:from:)` when a window leaves the list, `adopt(_:from:)` when it
  arrives from another workspace and `swap(_:_:)` when two windows trade slots. State kept per slot
  follows `join(_:in:)` and `leave(_:from:)`, called wherever a window takes a slot or gives one up
  (`Workspace.place`, `clear`, `takeSlot`, `remove`), so also when it is hidden or floats. Where a
  window that opens goes is the layout's answer too (`Layout.openingIndex`: `tall` keeps it out of
  the master section). A scrolling layout
  may also move the place a window joins the list (`ScrollingLayout.insertionIndex`), asked
  in the one place a window joins it (`Workspace.place`). So nothing outside the layout knows
  about it.
- **A step is asked of the layout** (`LayoutStep`: `grow`, `shrink`, `move` to a side,
  `swap` along the list). `Workspace.take(_:with:)`
  passes it to the layout in use, which answers `nil` if the step means nothing in it: the server
  then refuses, or does what the other layouts do, and names no layout. `layout ratio`, for one
  layout only, changes that layout's state through `Workspace.update(_:_:)` and refuses elsewhere.
  What the user is told stays in the server.
- **The opposite step takes back the last ones, in `pages`** (`StepMemory`). Two arrangements can
  grow into the same one, so no rule that looks at the arrangement alone leads back to each. The
  memory holds the arrangement the last step left, so whatever changes the windows since ends it.
  It isn't saved.
- **Left and right go by the frames, unless the layout has columns of its own** (`NearestBeside`,
  `Layout.windows(_:of:in:state:)`). One rule covers every layout: the nearest column on that side,
  in it the nearest height, and of two as near the last used. `pages` names its columns, as the
  next one can be on a page that isn't in view and the window last used there is the one wanted.
  A move in the other layouts trades places, since they have no column to join.
- **The order of use is one list** (`Workspace.used`): the tiled window with the focus and the
  floating one in front follow from it. Turning a page focuses the window last used there. It is
  saved, so a restart keeps it.
- **The strip's columns are runs of the list**, each window holding the `ColumnID` of its column
  (`StripLayoutState`); consecutive windows with the same ID share a column, so `focus`, `swap`
  and the other layouts keep working on one list. `window shrink` and `grow` walk one ladder (full,
  half, then 2, 3 and 4 windows in the column, `1/n` high each), changing one thing per press:
  `shrink` pulls the next column's top window in, `grow` lets the bottom one out as a half column
  of its own. One ladder rather than niri's separate width and consume/expel commands, because one
  key pair covers the use; a full-width column of several windows is out of the commands' reach
  (a mouse resize gives one). It
  replaces `window size half|full|quarter`, whose pairing of two consecutive quarters had special
  cases and stopped at two windows. The shape belongs to the slots: `swap` trades the two
  windows' columns, so a swap moves windows through the shape without changing it. A window
  joining the list lands after the column it would fall into, never inside it, so only `shrink`
  makes a column longer; one that already holds that column's ID (arriving late after a restart)
  goes back into it. Parts of a column can still end up apart with the same ID (a window put
  inside it in another layout, a hidden one left apart by `grow`), so
  `shrink` gives the part after the window it pulls in an ID of its own, and the packing caps a
  column at four: one step never pulls in more than one window, and a hidden window coming back
  to a full column starts the next one. Only in the strip: other layouts keep "right after the focused window", and
  a window put inside a column there splits it. A hidden or floated window keeps its ID and comes back into its column.
  Old saved sizes keep `full`; their quarter pairs come back as halves, since the state alone
  doesn't know the window order to pair them by. The windows go to their new places as in a
  swap, through the one retile (`animations.swap`; see "One retile for every layout").
- **The strip's widths are free, in thousandths of the view**: a mouse resize sets a column's
  width to any share of the view (at least a tenth), as niri's does, and the dividers between the
  windows of a column move as in `tall`. Unlike niri's, the edge between two columns both in
  view trades width between them, as `tall`'s divider does: two columns that fill the view keep
  filling it, so focusing one never scrolls the other away. An outer edge, or one next to a
  column out of view, changes its column alone, and the columns after it move along. Whole thousandths rather than a fraction keep "does the
  next column fit" exact; one geometry rule (that share of a page, halves of a point rounded up,
  as `IntegerBox.split` rounds two halves) gives halves and full columns their old frames to the
  point. The width and the row heights belong to the column's ID, so `swap` keeps them with the
  slots. The commands keep their ladder over the free widths, each press stepping to the next
  rung in its direction: `shrink` turns anything wider than half half, `grow` anything narrower
  than half half and a lone window wider than that full. Going straight to full from a narrow
  window skipped the half that two side by side need. Presets between them (niri's ⅓, ½, ⅔) are
  left out. A column's width is measured the same anywhere in the view, so the layout follows a
  resize without being told where the view is. The view isn't refitted while the edges move (it
  would scroll the dragged edge away from the pointer), only when the resize ends; meanwhile a
  column pushed out of view parks, as the drag moves windows toward their resting places.
- **`tall`'s master section is a count over the list**, as xmonad's `nmaster`: the first
  `mainCount` windows (`TallLayoutState`, 1 by default) are stacked in the left column. A
  workspace stays one ordered list, so `focus`, `swap` and the other layouts are unchanged, and
  `window promote` and `demote` are a move in the list plus one more or one fewer. An extension
  of `tall` rather than a second layout: that would have duplicated the layout, its resizing and
  its docs for one number, and `mainCount` 1 is exactly the old `tall`. The count follows the
  windows, unlike xmonad's: a closing master takes its place with it (`remove(_:from:)`), at
  least one window stays a master, and new windows open in the stack, so the section only
  changes when the user changes it. The cost of a count: reordering the list in another layout
  changes which windows are masters back in `tall`.
- **`hstack` and `vstack` are one `StackLayout` with an axis**, over `ColumnLayout` as `tall` and
  the grid are: the hstack is a column per window, the vstack one column of rows, so frames,
  resizing by an edge or a gap, and the least share a drag leaves come from the code that already
  does them for the grid. Two `LayoutKind`s bound to two fields of `LayoutStates` keep each
  stack's sizes apart, as the grid's are from `tall`'s.
- **A layout that scrolls** adopts `ScrollingLayout` (the strip and `pages`). The workspace owns the view,
  as it owns focus, and stores it as an anchor at a column edge (`ViewAnchor`: where a window's
  column starts or ends) rather than in points, so it survives display and gap changes. Both edges,
  because a column focused on the right should end the view, not start it: with columns that don't
  add up to one view, starting the view at it lost the column before it altogether. The view moves
  only as far as the focused column needs (as niri does), even where whole columns would fill the
  view a little further on. Preferring those (tried before) could scroll almost half the view
  to save a sliver: with columns of 45%, 55% and 50% and the view at the last, focusing the 55% one
  took the view back to the first two, hiding the column just left, instead of moving a few points.
  The cost: after a full column, focusing the first of two halves shows half the full column beside
  it, until the second half is focused. With half columns, the default, the least movement always
  shows two whole windows anyway. The layout answers where the view can
  rest, how it fits the focused window, and where a scroll lands, so the workspace and the server
  know nothing about columns. Layouts that don't scroll leave the view alone; switching to a
  scrolling layout fits it to the focused window. The frames depend on the view, not just shift with
  it: columns wholly out of view must lie wholly off the area. A swap keeps the view in its place in
  the list, whichever window is there after it: the windows move through the view as through every
  other slot. Following the window at its edge instead scrolled the strip a column on a swap.
- **The `pages` layout is a shape over the list** (`devdocs/workspace-model.md` has the model and
  why). `PagesLayoutState` keeps a place for every tiled window in list order, and sizes belong to
  the places; the list itself stays the one the other layouts use. What a window changed on its
  page by coming or leaving is kept with it (`PageChange`: the page without it and with it), so
  closing it puts the page back, and so does tiling, showing or sending back one that left. It counts
  only while the page is still one of the two and the place fits the list; else the list decides, and
  the page of the windows it was with. An app's windows come back in reverse, each to the page as it
  left it. `Departures` stays: it keeps the place in the list, which every layout needs, and `tall`'s
  master section. The shape follows the
  list in every layout, and choosing `pages` fills it anew. New limits (`layouts.pages`) forget
  what was kept, as it could bring back a page they don't allow.
- **A gap is a divider only if the layout follows it.** A page's outer edge lies between a window
  and one parked beside it, which looks like a gap between two windows; asking the layout what a
  small drag would change tells them apart without naming a layout.
- **One retile for every layout.** A change to a workspace on screen (a swap, `shrink`, a focus that
  scrolls the strip, a click on a window out of view) is animated from the workspace's `arrangement`
  before it to the one after (`Transition(retiling:to:on:duration:)`): the frames the layout gives,
  off the display for windows out of view. Windows in view at both ends slide and change size; a
  window coming into view is sized for its slot while still parked and slides in; one leaving waits
  at the display's edge and parks; one out of view at both ends stays parked. A layout that doesn't
  scroll has every window in view, so for it this is the plain slot-to-slot retile. The strip used
  to choose between a retile and a scroll by whether the window at its view's edge changed: a swap
  that kept the view went down the scroll and its windows changed size all at once. `ScrollPlan`
  does the work for both, and for the swipe, which runs it under the fingers. A window closing,
  floating or sent away leaves through it too, so in the strip the windows close the gap and one out
  of view slides in. The retile after a window event starts from the rows as they were before the
  event (`WindowManager.apply`): an intent ahead of the sync can change the model only, as handing
  the focus on from a closing window does, and in the strip that focus moved the view to one never
  shown, so the windows slid from where they never were. The carry to another display keeps the
  plain slot-to-slot retile (`init(retiling:to:duration:)`): its windows span two displays, and it
  is barred from a workspace that scrolls.
- **The strip's columns follow each other without gaps**, and a window partly in view shows the
  part that fits (`DisplayInfo.shows`: any of it on the display), at the right edge or, with a
  view that ends at a column, at the left. At an edge with a neighbouring display such a window
  parks instead once more than a quarter of it is past (see below). Narrowing it to fill the
  band in view was built and dropped: the window's width then differed from its column's, and
  everything reading a window's width (a scroll, a mouse resize) had to translate between the
  two.
- **A strip column is as wide as its windows allow** (`TiledWindow.minWidth`, `maxWidth`), for the same reason: a
  window that keeps its own width (System Settings) in a column of another made a gap or an
  overlap with the next column, and parked at a left edge reached into the display, as its parked
  frame came from the column's width. No API tells another app's size limits
  (`macos-behaviour.md`), so they are learned from where placements land, past a tolerance that
  keeps a terminal's rounding out. They are stored in thousandths of the view, the columns' unit,
  as a workspace's view is fitted without knowing its display's area; a window on a display of
  another width relearns them with one more retile. `LayoutStates` holds them (`LearnedWidths`),
  beside the other per-window state that follows a window to another workspace, and the layouts
  take their windows as `TiledWindow`s, a window as tiling knows it, so a layout other than the
  strip can use them too; storing them in the strip's own state would have lost them on a layout
  change. `WindowInfo` was the other candidate: it is what macOS last reported, owned by the
  server's registry, which the layouts and a workspace's view fitting don't have. The width set stays the intent,
  bounded where it is read, so a column gets it back once its windows allow it. A learned change
  is retiled by a reconcile once the placements under way and any slide are done (`WidthRetile`);
  the bound depends only on the learned limits, never on where windows are, so two windows can't
  push each other's columns back and forth. A wrong limit would stay, as erwin then asks only for
  widths within it: a report outside a limit drops it and stops learning from that window (an app
  that reports a size before it takes it would otherwise teach the same mistake at every
  placement). Nothing asks a window to try a width again: asking one that keeps its width moved
  the columns after it out and back at every `grow`. Instead `grow` and `shrink` walk their ladder
  over the width shown and skip a step the limits would leave unseen, so every press changes what
  is on screen or is refused; their steps by the width as set made a `shrink` that showed nothing,
  and by the width shown without skipping a `grow` that never let a window out. Waiting for a second placement to confirm a limit was the alternative; it would show
  every fixed-width window's gap until then.
- **At an edge with a neighbouring display, a window reaches at most a quarter of its width
  past it** (`NeighbourEdge`, the cap in `Parking.allowedX`), on every frame of a scroll or a
  swipe. macOS keeps about two thirds of a window on its display: one further past is pulled
  back within 30 to 90 ms, and further out it is handed to the other display, put under its
  menu bar and cut to its height, which it keeps (`macos-behaviour.md`). A strip swipe toward
  the other display showed that as a flicker there and a cut height. Up to 30% past, windows of
  every width stayed put, so a quarter leaves a margin. The part past the edge isn't drawn on the
  other display with "Displays have separate Spaces" on, which erwin asks for rather than
  handling it off (the other display would show that quarter). A window leaving the view
  through such an edge moves with the others until a quarter of it is past, then parks at once;
  one coming in waits parked and appears there (`ScrollPlan`, with the carry's `Track.Jump`).
  Making the whole scroll instant there, as a workspace switch is, was the other choice: the
  jump keeps the rest of the strip sliding, and only the column at that edge pops. Narrowing the
  window as it crosses was tried on real windows and read worse (the content reflows while it
  moves).
- **`tall` and `grid` share `ColumnLayout`** ("columns of rows"), which also does mouse resizing.
  It takes the slots' sizes in as `ColumnWeights` and gives them back after a resize; each layout
  keeps its own (`tall`: the master ratio and its row weights).
- **`grid`** fills columns two windows high, up to four columns, then three high and so on
  (`GridLayout.rowCounts`). Up to three windows it is `tall`'s shape. When the windows don't fill
  every column, the first column holds the leftover, so the master stands alone with an odd count
  and gets the most room. Four columns at most, because a fifth on a laptop display is under 300
  points wide. It has no master ratio: at four or six windows no column is the master's. Its
  column and row weights (`GridLayoutState`) are its own, not `tall`'s: a row slot means
  different windows in the two layouts, so a drag in one would show up oddly in the other. On a
  portrait display it is still columns: turning column layouts into rows there is a decision for
  `tall` and `grid` together. It is in the default cycle, between `tall` and `full`, although up
  to three windows `layout next` from `tall` then seems to do nothing: that costs one more key
  press, and leaving it out hid a layout that suits more windows than `tall` does.
  The ratio is clamped to 0.1…0.9.
- **A native tab group is one window, the tab shown (#114).** Each tab is a window of its own to
  macOS, but only the shown one is listed, and the hidden ones follow it when shown, so erwin
  tiles the group as one: the window system keeps the hidden tabs to itself, never reports them
  and never writes to them, and reports another tab shown in its place as `replaced`, which takes
  the old tab's slot, flags, strip size and focus (`DisplayRows.replace`). Only that tab may
  move: one that opened off its slot is put back in it (Terminal's first tab opens taller, #146),
  while tiling runs and nothing else moves it; the display isn't reconciled as a whole, which
  would also move windows that are mid-drag or mid-slide. Commands act on the
  shown tab, so on the group: `window close` closes that tab, as the app's close button does. A
  type in ErwinCore holding every tab was considered: every part that walks windows (the
  projection, the reconciler, parking, the registry, the state file) would have had to skip the
  hidden ones, for nothing erwin needs; the next-tab commands only need the shown tab's position
  in its group. Hidden tabs are told from windows on another Space by public API only, from tab
  counts and frames (`TabGroups`; `delays-and-heuristics.md`, Tab groups). What a tab change did
  is decided from states, what the app lists and the tab counts and frames, compared with what was
  tracked, never from which notifications came or in which order: macOS doesn't promise either,
  and rules that read meaning into a burst's order broke on each new app or macOS version (#146,
  #151, #153). The sequences recorded on real apps (`live-check ax-events --trace`) are replayed
  with a settle at every point a burst can be split at, and must end the same.
- **A window its app doesn't list gives up its slot** and keeps its place, as a hidden app's
  windows do (`WindowInfo.isUnlisted`, one path with `isHidden` through `isAway`). With public API
  a hidden tab and a window on another Space can't be told apart, so what a tab change did stays a
  guess, and a wrong guess left an empty slot for a hidden tab taken for a window, until a
  restart. The layout now follows what can be seen: each read of an app's windows marks the
  windows it lists and those it doesn't, whatever the guess, and the guess decides only where a
  tab goes in the list and the focus; wrong, it costs a reshuffle and the next read corrects it.
  A window on another Space gives up its slot too while it is away: erwind can't move it there.
  A read that fails says nothing, and one that lists none of an app's windows marks nothing,
  being more likely short than the whole app gone away. Two flags, not one, so `erwin window
  list` says why a window has no slot. The private Space API would tell the two apart; it stays
  out, as this makes a wrong guess harmless rather than rare.
- **Moving between tabs is a command of its own, `window focus next-tab`/`prev-tab`.** `next` and
  `prev` stay window to window: predictable with many tabs, and the same in every app (browser
  and editor tabs aren't windows). What erwin adds over the app's own `cmd+shift+]` is going on
  past the group's last tab to the next window. A group moved into shows its first tab going
  `next` and its last going `prev`, so the tabs of a workspace are walked in order and `prev-tab`
  goes back to where `next-tab` came from; landing on the tab a group shows was tried first, and
  going back and forth felt unnatural, as it led to a different tab each way. So the command
  also reads the tabs of the window it moves to, but only when it leaves the group
  (`Workspace.windowToEnter`): that window's app may not answer, and a switch within a group
  shouldn't wait on it. A window without tabs is one tab. `focus.tabs = "within"` makes `next`
  and `prev` walk tabs too, for one pair of keys over everything: they then are `next-tab` and
  `prev-tab`, first and last tab included, so the two ways can't drift apart; `master` is
  unchanged. A string, not a boolean, so other ways through tabs can be added. The controller
  decides from the config (`TilingController.tabTarget(standingFor:)`); the domain only maps
  `next` and `prev` to their tab targets (`TabTarget(walking:)`). The tab shown is
  read from the app when the command runs (`WindowSystem.tabs(of:)`), never kept: a hidden tab
  can close or move without a notification, so a kept position would go stale. Selecting is
  `AXPress` on the tab button, which needs no mapping from buttons to windows; the tab shown then
  replaces the group's window as any tab switch does. A group whose app isn't in front is
  focused first, so keys reach the tab.

## Workspaces and parking

- **Parking.** A window of an inactive workspace sits just past an edge of its display, at its own
  height, with 1 point inside the visible frame (macOS pulls it back if it is further out; see
  `macos-behaviour.md`). The edge is the right one, or the left one if only the right side has a
  neighbouring display (`DisplayArrangement`).
- **The workspace axis** (`workspaces.axis`, `WorkspaceAxis`): a display's workspaces lie side by
  side (the default) or one above the other. The model, the commands and the order don't change:
  only where a switch and a swipe go does, so it is a value given to the slide plan
  (`SlideMotion`), the picture slide's offset and the swipe's route (`SwipeRoute`), never part of
  Tiling's state. It exists so the strip, whose view scrolls sideways, doesn't compete with the
  workspaces for the horizontal axis: a layout decides how windows lie inside a workspace, and
  never how you get from one to another (`strip-concept.md`). On the vertical axis the windows
  jump (they can't leave through the top or bottom), and pictures slide up or down when
  `slides.mode` allows them.
- **A swipe up or down on the vertical axis steps without pictures, it doesn't follow.** It
  switches once the fingers lift, past half of `gestures.swipe-distance` or on a flick
  (`WorkspaceStepSwipe`), as the command does: windows can't follow the fingers vertically, and
  doing it through the command keeps one meaning for the input. With pictures, they follow (see
  "Swipes as pictures"). It has an
  interaction of its own (`steppingWorkspaces`), because it places no windows. The overview's
  swipe needs another gesture there (see "Which swipe does what is a setting per action").
- **Which swipe does what is a setting per action.** `gestures.workspaces`, `scroll` and
  `overview` each name their swipes (`GestureBindings`): a finger count, 3 or 4, with a direction
  or without, when the action gives it (along the axis for the workspaces, sideways for scrolling,
  up and down for the overview). With vertical workspaces the swipe up and down switches them, so
  the overview had none left; a fixed table keyed on the axis couldn't give it one. Settings per
  action rather than a table of gestures, because they read as what users ask ("which swipe opens
  the overview?"), and a gesture without a direction can't break the picture matching the
  geometry. A direction against it is allowed (`scroll = "swipe-3-vertical"` on the horizontal
  axis): chosen on purpose, it costs the match. The overview may share no gesture with the others,
  checked once `workspaces.axis` is known, as a config error: it opens on any workspace. Switching
  and scrolling may share one, today's strip exception: scroll wins where the layout scrolls. A
  `SwipeUpdate` carries its gesture and a travel that counts the same way in every direction,
  fingers up as fingers left (towards the next), so every action takes any direction through the
  same sessions. The listener runs a recognizer per bound finger count. Once its direction is
  decided, a swipe keeps it until the fingers lift: a vertical swipe used to end when it turned
  sideways, which also ended one brought back past its start (#313). Pinch is deferred: whether
  the gesture tap sees one is still to be measured (`strip-concept.md`, D5).
- **The slide is horizontal**, because macOS won't let a window leave through the top or bottom.
  `next` moves the current windows out to the left while the next workspace's come in from the
  right. Every window moves by the same offset, its x kept within `Parking.allowedX`.
  `move-to-workspace` without `--follow` slides only the moved window out, towards its workspace.
- **With `--follow`, the moved window is carried over the slide.** It stays on screen and
  travels straight to its slot on the target workspace, resizing on the way. The workspaces
  slide first (the first 85% of the slide); the window waits a fifth of it, as if lifted while
  the old workspace slides away under it, and lands last, easing out, in the gap the new
  workspace brought in. So the eye sees where it goes, then the room made for it, then the
  window going there. With the window sliding in with its new workspace, or moving in step with
  the page, it seemed to stay where it was; with the window first (tried in the first version),
  it reached its slot while the old workspace was still in view. Each track has its own span and
  pace (`Track.span`, `Track.Pace`) for this.
- **A carry takes over a slide still under way.** Every other command first finishes a running
  slide, and the windows jump to where it was taking them. A move that carries its window
  (`WorkspaceController.takesOverSlide`) lets the slide run, and its own slide starts each window
  from where the running one last put it (`RunningTransition.frames`, `SlidePlan.takeOver`), so a
  window moved there and back turns around. The old slide's other windows (a workspace carried
  past) go on to where it was taking them, from where they are, with the page. Only a carry
  takes over, and only a workspace slide is taken over: a workspace switch during a slide, or a
  carry during a swap's or a drop's animation or a released swipe, finishes it first, as any
  command does. Where a floated window caught on its way is isn't remembered as where it
  floats.
- **Nothing slides onto another display.** On a display with a neighbour beside it, switches are
  instant. Making only the windows that would cross jump was tried and looked worse than switching
  instantly. The one exception is a window carried there: sent to the workspace on screen on
  another display, it travels across into its slot, landing last (`CarryTiming`), while the
  display it goes to makes room and the one it left closes the gap, over `animations.retile`
  (`Transition(carrying:)`). Sent with `--follow` to a workspace that isn't on screen there,
  the window is carried over the slide that brings it into view (`SlidePlan.carry` from the
  other display, `SlideCarry`), while the display it left closes the gap with the page
  (`Transition.closeGap`, its windows read after the slide's sync, from where they are, so the
  slide plan stays one display's); beside a display, where that switch is instant, it still goes
  at once. Such a carry never takes over a slide under way: one elsewhere is finished first.
  Without `--follow`, a window sent to a workspace not on screen there travels across to its
  parking spot past that display's free edge (`carryAcross`, ending where
  `TilingSnapshot.restingFrame` says it rests), and that display goes on showing what it shows;
  not to a display with one beside it, where it would cross all of it, as with `--follow` there
  it goes at once.
  Only that window crosses; workspaces never do. A floated window is carried the same way, to
  where it floats there (`TilingSnapshot.restingFrame`: the same place, carried over) instead
  of into a slot. The same place is relative to the display (`DisplayGeometry.frame(carriedFrom:
  to:)`): the window keeps its share of the room around it, so one centred on a small display
  lands centred on a large one, and one against an edge stays against it (the same offset from
  the top left put a centred window off centre on a display of another size). Its size scales
  with the display too, by the square root of the ratio of the visible areas, the same on both
  sides: scaling each side by its own ratio would change the window's shape (a square one would
  come out tall and narrow on a portrait display), and a factor from the smaller ratio would
  shrink the window on every trip there and back. It is then shrunk to fit, the one case a trip
  back doesn't undo. On one display, with `--follow`, it floats at the same place on the target
  and so stays put while the page slides underneath. A scrolling layout on either display still
  jumps. It crosses the border in one jump
  (`BorderCrossing`): up to the edge of its display facing the other one, then from the
  matching edge of the other display into its slot. It jumps where its way divides, though
  never so near either end that a leg vanishes (`CarryTiming.jump`). Only a window that is on
  screen and seen (tiled, or floating with its app not hidden) is carried, and the others start
  from where they are, so one out of its slot goes back into it, as a reconcile would put it.
  Moved across step by step, it jumped back and forth several times (measured,
  `macos-behaviour.md`): macOS puts a window straddling the border below the menu bar of the
  display holding more of it. A carry onto another display can't be taken over: a carry on
  that display started while it runs lets it land first, so the window isn't read where the
  second command caught it (a floated window would stay there).
- **Slides as pictures, opt-in (`slides.mode = "pictures"`).** A command's switch can cover the
  display's visible frame with a panel of pictures (ScreenCaptureKit), place the real windows at
  their ends under it, slide the pictures with Core Animation and lift the panel. It is smooth
  whatever the apps do, and it slides on a display with a neighbour beside it too, since nothing
  real crosses. It doesn't replace the windows' slide: the setting asks, the Screen Recording
  permission can only bring it down to `windows`, and `windows` stays the default, as pictures
  need the permission and freeze content for the slide (measured 2026-12-12: the first frame 26
  to 56 ms after the command, 93 to 116 ms on the first switch after a start, about as quick as
  the windows' slide and no different to the eye on one display). Decided in ErwinCore
  (`SlideMode`, `PictureSlide`); the controller returns `.slidePictures` with the same plan's
  `transition` as its fallback, for when the pictures can't be taken. A carry (`--follow`) and
  an instant switch keep the windows' slide: a carried window can come from another display,
  which the panel doesn't cover. The run is its own `Interaction` (`.slidingPictures`), its
  windows counted as moving from the start, so no sync or reconcile moves them uncovered; ending
  it early places what it hasn't placed yet, then lifts. The groups move by an offset vector and
  a scale, so a vertical axis (`strip-concept.md`) passes another vector. Pictures of arriving
  windows are taken once they are in their slots (a parked window captures blank), so the slide
  starts on the leaving pictures and the arriving ones join their moving group as each comes.
  Windows erwind doesn't track are pictured where they are, behind both groups, since they don't
  move in the windows' slide either. Every picture is taken with the window's shadow, as the overview
  takes the current workspaces' (`WindowPicture`), so the panel's first frame is the screen as it
  is, corners and shadows included; every window pictured is on screen when taken.
- **Swipes as pictures, the slide a step at a time.** With `slides.mode = "pictures"`, a sideways
  swipe on the row covers the display with the current workspace's pictures at its first touch;
  the pictures follow the fingers, and when a side first shows its plan's `finals` are placed
  under the panel and its pictures taken there, as the picture slide takes the arriving ones
  (`PictureSwipe`, beside `SwipeSession`, which steps windows and nudges where this steps
  placements and a progress). A side's windows stay out under the panel until the fingers lift,
  and the presenter keeps its pictures, so a swipe turned back and forth shows them again: taking
  them anew at each crossing of the start left the incoming workspace empty for 60 to 70 ms each
  time (measured, three windows), a bump the fingers feel. On release the pictures settle as
  `Snap` decides, the windows of a side it doesn't settle on placing their `returns` first, and
  the settle runs as a `PictureSlideRun`, so ending it early is a picture slide's. The first
  showing of a side still waits for its pictures: a parked window captures blank, but its slot
  under the panel doesn't. Steps before the
  panel is up only move the offset; its first frame is the screen as it is, wherever the fingers
  are then, and the rest of their way on that side goes the whole way (`LateStart`, as the
  overview's swipe up): catching up with them showed as a jump at the start. Pictures
  that can't be taken, or fingers lifted before the panel is up, hand over to the windows'
  swipe from where the fingers are. On the vertical axis the same `PictureSwipe` takes a swipe up
  or down (fingers up bring in the next workspace), its pictures moving vertically; without
  pictures it steps (`PictureSwipe.Fallback`).
- **A jump is part of the track.** The carried window's way is one `Track` with a `Jump` in it:
  `position(at:)` and `size(at:)` give a frame on one side of it or the other, never across,
  for whoever reads the track (the animator, a swipe, a run part of the way). Two tracks for one
  window, tried first, needed a rule in every reader (the animator moving only one of them a
  frame, `startFrames` taking the first) and still went wrong where a reader had none. A track
  waits before its span, and after it is put at its end on each frame, so a step the app missed
  is made up.
- **Focus.** Focusing a parked window (cmd-tab, a click on the Dock) switches to its workspace.
  It switches only once that focus has lasted 60 ms: an app with windows on two displays can
  report the window it remembers on the way to the one asked for, and no order of the focus calls
  avoids it (`macos-behaviour.md`, "An app's focus across displays"). Waiting rather than ignoring
  the app's other windows for a while means a focus that stays is late, never lost (a newer focus
  or a command replaces it), and covers clicks, where erwind asked for nothing.
  A focus that lasted isn't followed if the standard window that held the focus before it is gone:
  no longer in the registry (a close) or no longer known to the window server (a quit, before
  Accessibility reports it). macOS chose that window, not the user, so erwind focuses the current
  workspace instead (`ParkedFocusVerdict`). Asking once, when the wait ends, works in either order
  of close and focus and adds no delay. Only the window holding the focus counts, so a background
  window closing takes nothing away, and only a standard one, since a dialog closing and then
  focusing a parked window is the app's intent. A closed window counts for 60 ms: when an app's
  last window closes macOS focuses nothing, and a cmd-tab long after is the user's. A splash window
  closing as the main window opens on a parked workspace is declined, if the splash is standard.
  **After the focused window closes, the window that takes its place in the list gets the focus**
  (#126), whichever window the app or macOS picks: the same with every app and every macOS, and
  predictable from the layout, as in xmonad. A layout that shows the windows page by page keeps the
  focus on the page while it has a window (`Layout.pages(of:state:)`, one page unless it says
  otherwise). Apps pick their most recently used window, and macOS
  27 reports that pick before the close, macOS 26.7 about 50 ms after it, and some apps pick
  nothing (`macos-behaviour.md`, "The focus after a close"). So the interpreter keeps the window a
  focus nobody asked for just left, for 100 ms (`focusHandoverMemory`): a close of it counts as a
  close of the focused window. erwind then takes the successor from the list, which still holds
  the closed window (`Workspace.successor(of:)`), and focuses it. For the 60 ms after, a focus in
  view on another listed window is taken back to it (`FocusAfterCloseVerdict`), on the display the
  user was on, even to an empty workspace, because what they type or open next belongs there. A
  window on no workspace (a dialog) or one opened since the close is followed, and so is a pick
  on the same display when nothing closed (a hide, a quit the window server knows of first). Rejected: focusing the successor
  only when no focus arrives within a short wait, which keeps two behaviours depending on the app.
  A focus that lasted on a window of the app erwind asked for another window of, up to 200 ms ago when the wait ends,
  isn't followed either: the app ended on the window it remembers, so erwind asks for the wanted
  window again, once. If the focus stays, erwind follows it, so keys never stay on a parked window.
  cmd-` to a parked window is a real move and is followed: the 200 ms is short so that only one
  within about 140 ms of erwind's own focus on that app is asked back. The next one goes through.
  erwind ignores the focus events its own focus calls cause, so a quick `next`, `prev` doesn't
  switch back late. On an empty workspace erwind makes itself frontmost, so keys never go to a
  parked window.
- **The registry takes where a placement landed at once.** `WindowMover.place` reads each
  window back after writing it (the app may have rounded or refused the size), and
  `WindowManager` records those frames in the registry straight away. The app reports the same
  frame, but only after the current event or command is done, and a decision made before that saw
  the frames from before: every command first ends a running slide, so a switch right after
  `window float on` recorded the floated window's old slot as where it floats (found in the VM).
  Reconcile had the same gap (#121): in a burst of window events, a window the last reconcile
  moved and this one puts back looked already in place, and the app's late report, a plain move,
  triggers no reconcile, so it stayed where the last one left it (two windows of a hidden app
  shown one event at a time overlapped). One frame per window, so every reader agrees; a move by the user or the app arrives as a report
  and overwrites it, as before. A slide's steps and a move in passing aren't read back, so they
  record nothing: their final placement does. A check that reads a frame that is too new for it
  would need the report itself; none does so far. (A first fix kept the landed frames in
  `WindowMover` beside the registry, with a timeout; two sources for one frame disagreed, and a
  user's move right after a placement lost to erwind's.)
- **A floated window belongs to its workspace**, flagged `floating`. Out of every workspace it
  showed on all of them, and tiling it again needed its place remembered on the side; a slot
  number drifts (float slot 3, close slot 1, and it comes back a place too late), so #49's
  remembered slot was dropped for the flag. A floating window parks with its workspace (a switch
  and a swipe slide it with the tiled ones) and comes back to where it was when the workspace left
  the screen: `Workspace` remembers that frame then, and only then. While it is on screen, where
  it is is where it should be, so `reconcile` leaves it alone; tracking every move to enforce it
  would fight the user over a late echo. Focusing a parked one brings its workspace into view, as
  for a tiled window. A workspace that comes back focuses the window that had the focus last,
  floated ones included (`Workspace.lastFocused`): focusing a tiled one would raise it over a
  floated one that overlaps it, and macOS raises a window above another app's only by focusing it
  (`macos-behaviour.md`, "Raising without focusing"). `swap` skips it, and while it has the focus,
  `swap`, `promote` and `demote` change nothing: they say "the focused window", and moving tiled
  windows the user isn't looking at surprised. `focus next|prev` walks it in its place in the
  list (#129), as xmonad does, unless `focus.floating = "skip"`; never a hidden app's window.
  `Workspace.focused` stays tiled: a floated window focused is `focusedFloating`, and the walk
  counts from `lastFocused`. Letting `focused` float would have reached everything that reads it
  as a slot (where a new window goes, `swap`, the strip's view). In the `float` layout every
  window is walked alike, whatever the setting, as none is tiled there; the `floating` flag stays,
  so another layout floats again exactly the windows the user floated. One that leaves every workspace
  (minimized, a display without a row, `tiling off`) stays in `bookkeeping.floated` and joins a
  workspace again floating once it can. The saved state lists each workspace's floating members
  with their frames, and its `floated` list still names every floated window, so an older erwind
  reads them as floated on no workspace.
- **Dialogs** belong to no workspace and stay visible everywhere: they belong to their app's
  window, and parking one could hide a question the user must answer.
- **A floated window moves out of its slot** (`FloatedFrame`), sliding there with the windows
  that take its place (`animations.retile`). Left in its slot it sat flush with the tiled windows
  and didn't look floated. On each axis the slot doesn't span, it moves 30 points toward the
  middle of the tiling area and keeps its size; on an axis the slot spans it can't move without
  leaving the area, so it shrinks by 60 points at both ends instead. A window shrinks only where it
  has to: shrinking on every side looked wrong for a window beside another. Tiling it again
  slides it back the same way, in the strip too. Floating the window at the left of the strip's
  view moves the view on, so the view doesn't come back when it is tiled again, as for a hidden
  window.
- `prev` and `next` wrap; numbers are 1-based and range-checked.

## Several displays

- **Workspace numbers are global.** Each workspace belongs to one display; a display's row is its
  workspaces sorted by number. `workspace 5` switches on the display that holds 5; `prev` and `next`
  stay in the focused display's row unless `--within all` says otherwise.
  `apps.<app>.workspace` uses the global numbers.
- **How far `prev` and `next` reach is a flag, `--within workspace|display|all`, not a setting**
  (#238). Commands are actions and the config holds general settings; how far a step goes is part
  of the action, and one word serves every command that steps (`window focus`, `workspace focus`,
  `window move-to-workspace`). One flag with a value, like `logs --level`, rather than three
  flags that exclude each other: it can't be given twice, and maps onto one type (`StepScope`).
  Each command keeps its old default, so nothing changed for existing bindings. `all` follows the
  rows, display after display, not the numbers, so a workspace moved to another display is
  reached where it now is. `window focus` past a workspace's last window skips empty workspaces and
  enters the next at its first window (`prev`: the last), so the walk has one fixed order and `prev`
  undoes `next`; with tabs walked, it crosses after the last tab. `next-tab` and `prev-tab` take
  the flag too, whatever `focus.tabs` says: they always walk tabs, so they step like `next` and
  `prev` with tabs walked, and the two ways of walking tabs agree (#248).
- **`displays.<n>.workspaces`** lists a display's workspaces; a display without a list gets
  `workspaces.count`, numbered on from the previous display.
- **Display numbers**: the one with the menu bar is 1, the others follow left to right, then top
  to bottom. Displays are recognised by UUID (`DisplayKey`), which survives replugging, clamshell
  mode and reboots.
- **A rest on an empty workspace focuses it, keys included,** with focus follows mouse on, as
  switching to it would. Moving only the focused display left it and the keys apart: `window swap`
  followed the pointer while `window close` followed the keys. A workspace with windows gets the
  focus through the window rested on, so a rest over its wallpaper does nothing.
- **Commands and the menu bar act on the focused display; swipes on the display under the
  pointer.** Each display's menu bar can't show different content through public API (the other
  copy is a replicant), so the items show the focused display's row.
- **Displays that come and go.** erwind acts 1 s after the last screen-parameters notification.
  Until then the lists hold still. A display's workspaces join display 1 when it goes away and go
  home when it returns: home is the configured display, or the one `move-workspace-to-display`
  pinned. Then every window is placed again, parked ones included, since macOS moves them.
  Before that, every observed app's windows are read again: a window erwind stopped tracking
  while it stayed open joins as a new window (on the current workspace of its display), since
  nothing else would find it before an event names it.
- **Displays that settle at the lock screen wait for the unlock.** A wake that changes the
  displays settles them while the screen is still locked, when macOS shows no windows (#43).
  erwind looks again every second and places the windows once the screen is unlocked.
- **A write that says the window is invalid forgets it, unless the screen is locked**: then every
  window answers so, and none closed.
- **Moving windows between displays.** A window dragged onto another display takes the slot under
  the pointer, with a preview. One that changes display any other way goes last in that display's
  current workspace. erwind notes each window it sends to another display and holds it on its
  workspace until the move is reported, so several moves at once don't pull windows apart.

## Mouse and trackpad

- **Mouse resizing** moves the layout's dividers live, throttled (`[mouse] follow-interval`, 16 ms)
  because every resize makes the app lay out again. The interval counts from the end of a step, not
  its start: the moves echo back as notifications to read, and the dragged window's own updates,
  which drive the drag, wait behind them (measured: `devdocs/macos-behaviour.md`, Speed). While a resize is in progress
  the neighbours get two writes without a read back (`FrameWrite.inPassing`); the drop settles
  them. Stack heights are kept per slot.
- **Move by drag**, not swap: the dragged window goes in at the place in the list whose slot is
  under the pointer (`Workspace.dropPlace`, the same rule as an arrival from another display), and
  the windows in between shift by one. A swap moved a window the user never touched to the far
  end of the layout; making room keeps the others in order, and is what a drop onto another
  display already did. The window's own place is tried first, so over its own slot (in `full`,
  everywhere) nothing moves. The move is a swap with each window on the way, so the slots keep their
  shape and the windows move through them, as `window swap` does: in the strip, a window dropped on
  a column takes its width and rows. A hidden window keeps its place in the list, as in a swap, so
  it comes back to the slot it left. The view stays still while places are tried and previewed
  (`Workspace.moving`), and fits the dropped window once it is in, should it have landed in a column
  cut at the edge. Moving the window with its own column instead put it under the pointer from more
  than one place, or none (a quarter over a half column), and the strip changed width under the
  view; a view that followed its anchor window or fitted itself to the dragged window put it under
  the pointer from almost any place, and windows out of view slid in. Previewed live; a drop in a
  gap keeps what the preview shows, one outside the visible area or over its own slot snaps back.
  The dragged window keeps its size
  during the preview (resizing it without animation felt awkward, and animating it would
  re-layout the app every frame). The windows the preview moves slide there, resizing on the way
  (`animations.drag-preview`). The animation belongs to the drag (`DragPreview`), not the slide,
  so the drag goes on; a new place takes each window over from the frame it was last given.
  The preview over another display (room made there, its own display closing up) animates the
  same way, and so does going back from it: the windows going back and those the move preview
  moves are one preview, so none jumps to its slot first (#170). `DragSession` returns only the
  windows whose place changes between what the preview showed and what it shows next, so ending
  a drag writes only to windows the preview moved. A preview to or from another display moves
  the windows at once when a display it touches scrolls, as a drop there does.
  Ending the drag places the preview's finals first, then puts the moved windows back whatever
  the registry says: queued steps are reported back late, so the registry can't tell where a
  window the preview moved is.
- **A drop can slide the windows into their slots** (`animations.drop`, 0 by default, so a drop
  puts them in place at once unless it is set), the dropped one included,
  changing size on the way as in a swap; jumping from under the pointer was the one change in
  tiling that didn't animate. It takes in the windows of the displays the drop touches (the
  dragged window's own, the one it arrives on, one an arrival preview made room on), each from
  where erwind last put it, not from the registry: a preview still under way hands over the
  frames it gave its windows, and a window moved with the modifier is where the pointer took it
  (`ModifierGrab.frame(movedTo:)`), since neither kind of step is reported back at once. It runs
  as a slide, so a command jumps it to its end, the sync leaves its windows on their workspaces,
  and a new drag can't start until it is done. A drop that moves a window out of view or
  into it (a strip whose view the drop scrolls, or that an arrival shifts) jumps, as such a window
  would slide across the display; a drop among the windows in view slides in every layout. The
  windows jump after a resize too: the layout followed it as it went, and the last
  step, made in passing, isn't in the registry yet, so an animation would start the windows a step
  back (REFACTORING.md: knowing where erwind last put each window).
- **Moving and resizing with a modifier** (Option by default): an active event tap holds back the
  mouse-down; past 4 points it becomes erwin's move or resize and the rest of the gesture is
  swallowed, otherwise the held click is posted again so it reaches the app. The tap runs on the
  main thread like the other taps; if macOS turns it off for being slow, erwind turns it back on
  and drops the held press. A tap on its own thread is the fallback if that happens in practice.
- **The active tap exists only while a press may be erwin's** (`PressTakeover`): while exactly the
  modifier is held (a listen-only `flagsChanged` tap tells), while the gap cursor shows, and until
  a gesture's button comes up. Removing the Accessibility grant from a process with an active tap
  in place can stop all input until a forced restart (reported, seen once), and listen-only taps
  are not affected; most of the time there is now no active tap to freeze on, and ordinary clicks
  don't wait for erwind's main thread. Arming costs 0.04 ms and is live about 1 ms after the key
  (measured); a modifier-click made before then, or while the main thread is busy, goes to the
  app. Arming on a thread of its own would close that gap, if it shows in daily use. The tap is
  invalidated, not just disabled, since whether a disabled active tap is safe is unknown.
- **erwind follows the Accessibility permission for as long as it runs**, not only until it is
  first granted: at the `com.apple.accessibility.api` notification and every second, and once it
  is gone it hands over to itself (every tap and observer goes, the windows stay where they are)
  and carries on with the workspaces when it is back. Removing the entry from the list posts
  nothing and leaves `AXIsProcessTrusted()` true, so only the docs (`erwin stop` first) guard that.
- **Resizing by dragging a gap** goes through the same active tap: a left press with no keys is held
  when `GapGrab` finds it between two slots in view and the window server has nothing in front of
  it there, and a drag then resizes the window before the gap (its right or bottom edge) through
  the layout, as a resize with the modifier does. The tap is armed only while the gap cursor shows,
  the same decision as the press's, so other clicks never reach erwind. Not chosen: invisible windows in the gaps (a
  window per gap per display, kept in step with every layout change, slide and swipe, and stacked
  above the desktop but below every other window, which macOS can't promise across apps), or one
  window behind all others (it would take every click on the desktop). Neither shows a resize
  cursor for sure either: an app in the background may not be able to set it.
- **The gap under the pointer shows the resize cursor**, set by an empty window of erwind's over
  the gap, at the normal level (another app's window brought over the gap covers it). It follows
  the pointer's moves, which are watched while `mouse.gap-resize` is on, and is checked again
  after anything that moves windows and when a slide, swipe or drag starts or ends (hidden
  meanwhile; during a gap drag it follows the gap, so the cursor stays). The window list is read
  only when the pointer comes to another gap. The window server's stacking leaves erwind's own
  windows out, or that window would be in front of the gap it marks. The cursor needs the window
  to take mouse events (so a click in a gap lands on it, not the desktop) and the private
  `SetsCursorInBackground` call; `NSCursor.set()` alone, from the background, is undone at once
  (see `macos-behaviour.md`). A white bar drawn in the gap was tried first and dropped: the
  cursor alone says enough. It is the cursor of a window's own edge, not the divider cursor with a
  bar between its arrows, since dragging a gap resizes windows too; macOS 14, which lacks that
  cursor, gets the older one with the bar.
- **Focus follows mouse** (off by default): focus and raise the window the pointer comes to rest
  over, through the same call as `erwin window focus`. Only pointer movement triggers it, so a keyboard
  focus is never undone by a still pointer; only windows in view count, and only inside a display's
  visible frame. No pointer warping.
- **Swipes**: a listen-only gesture tap feeds a `SwipeRecognizer` (touches to an offset, locked
  sideways), a `OneEuroFilter` smooths it, the windows follow the fingers, and on release `Snap`
  picks the neighbour or the way back. The swipe's target is an enum (`SwipeTarget`): the workspace row
  or a scrolling layout's view. `SwipeSession` (ErwinCore) decides each step and the ending as
  values (`SwipeStep`, `SwipeEnding`); the server only paces the steps and carries them out, so the
  swipe is unit tested without a manager. A drag works the same way: `DragSession` decides what
  the preview moves and what a drop does (`DragDrop`), and `+Drag` carries it out.

## Screen notice

Choosing a layout shows its name in the middle of the focused display for 0.75 s, since the menu bar's symbol is easy to miss. macOS has no public element for this (the volume and brightness overlays are private), so `MacScreenNotice` is a borderless non-activating panel, click-through, with the HUD blur material at 60% opacity, a bright edge, a highlight along the top and a shadow: compared on a real display with `NSGlassEffectView` in its styles and tints and with the other blur materials and opacities, it read best, and it needs no check of the macOS version. It is a port of its own, like the gap cursor (`ScreenNotice`, a short text, as it serves two notices): the controller decides, an effect carries the text and the display's visible area, and the show and fade timing stay in the platform as a matter of looks. Setting the layout a workspace already has shows it too: it answers "which layout is this?". `layouts.notice = false` turns it off.

With `workspaces.notice = true`, every workspace switch shows "Workspace <n>" on the display that shows it: a command, a swipe, a focus on a parked window, a window followed to a parked workspace of another display, a workspace moved to another display. The focus moving to another display alone shows nothing, whatever moved it (the pointer, a click, `workspace focus` on a workspace already on screen there): no workspace changed, and with focus following the mouse every crossing of the pointer showed one. A switch where no window changes its frame (between two empty workspaces, the only window moved along with `--follow`) otherwise shows only in the menu bar. It shows at every switch, not only at those without motion: a rule that holds every time is easier to rely on, and it needs no decision about what counts as motion. It is off by default, since the slide shows most switches already, and a separate switch from the layout notice, as they answer different questions. The overview shows nothing: it marks the current workspace itself, and a notice over its cards, or over its zoom into one, hid what it shows. Nor does a display that goes away, which moves the focus without anyone asking for a workspace.

The notice follows the model, as the menu bar item does: `WindowManager+WorkspaceNotice`, called where the model is set, compares the workspace number the focused display shows before and after. A notice returned by the controllers at each path that changes the workspace missed some (a window followed to another display's workspace on screen, a focus on a window there, `workspace move-to-display`), and each new path would have had to remember it.

## Failure notices

Commands are bound to keys through skhd, Karabiner or Raycast, which throw away what `erwin` prints, and the log is read only once something looks off; so a failure the user should act on (a config file that can't be read) went unseen. erwin posts those as macOS notifications.

- **Notification Center, not a panel of erwin's own.** A notification stays in Notification Center until read, macOS lets the user turn it off or change how it shows, and a click can open what to fix (the config file, else the log). It needs a bundle: `UNUserNotificationCenter` raises an exception in a bare `erwind`, so only `Erwin.app` makes a `MacNotifier`, and a bare `erwind` logs `notice skipped` (its terminal shows the error anyway).
- **A port of its own** (`Notifier`), like the layout notice: the manager decides what to post (`notify`, one entry point), `MacNotifier` only posts and carries out a click.
- **One kind of failure, one key.** A notice replaces the one with its key still on screen. `NoticeGate` (ErwinCore, pure) holds back the same notice (key and text) posted less than 10 s ago, so a reload repeated on a broken file, or a hotkey held on a failing command, posts once, while another error of the kind goes out at once. When the failure is over (the file is read), its notice is withdrawn and the gate forgets the key. The gate compares offsets on the manager's clock, so the scenario tests step it.
- **`notifications.enabled` can't hold back a broken file's notice:** erwind starts with the defaults then, where it is on. Reading that one key from a file that doesn't parse wasn't worth it.
- **What notifies:** a config file that can't be read, at the start (where erwind uses the defaults) or on `config reload` (where the current settings stay); a command that failed from a hotkey; erwind not running. Permission and input problems come next (plan in `plans/notifications.md`). `notifications.enabled = false` turns them off.
- **The client decides whether anyone saw an error.** Only `erwin` knows whether its error output is a terminal (`isatty`): if it isn't, nothing shows what it prints, and it sends erwind a `notice` request with the command and the error (`FailureReport`, ErwinClient, pure). The router answers that request, not the manager, so an error refused for want of the permission is posted too. When erwind can't post (it isn't running, it is a bare `erwind` without a notifier, it is an older build, or `start`/`stop`/`restart` failed), `erwin` posts through `osascript` (`DesktopNotice`): macOS shows it as Script Editor's, and it can't read `notifications.enabled`, but these are failures no running erwind can report. A file next to the log remembers the last one, so the same notice isn't posted again within 10 s. Queries (`window list`, `status`, `ping`, `config get`, `debug`) are never posted: scripts and status bars run them, often every second, and a hotkey doesn't.
- **Declined is not an error.** A command with nothing to act on ("no window to focus", "need at least two tiled windows to swap") answers `declined`: it exits with status 1 as before, so scripts see the same, but it isn't posted, or a key pressed on an empty workspace would raise a notification each time. `Refusal.declined` in the controllers, `Response.declined` on the wire.

## Workspace names

`[workspaces.<n>] name` is what a workspace is called on screen, in the switch notice and the overview; the number stays its identity in commands, app assignments, the saved state and the overview's keys. A name that commands took as well would have to be unique and never look like a number or `next`, and renaming a workspace would break key bindings. A number no display has can be named: whether a workspace exists depends on `count` and the displays connected, and a config shouldn't stop being readable when those change.

In the overview's column the side margins grow with the longest name, up to a limit, rather than cutting every name to the four letters that fit beside a number. ErwinCore lays the column out and can't measure a font; it estimates the width instead of asking through a port, since being off costs only a little of a strip's room, or a "…".

## Overview

`erwin overview show` shows every display's row of workspaces as cards, each with its windows in miniature, like Mission Control but keeping erwin's workspaces.

- **Pictures, not smaller windows.** Accessibility can only set a window's frame: a smaller frame makes the app lay its window out again, and its minimum size stops it. Scaling another app's window needs the WindowServer's private transform call, which macOS takes only from the Dock (yabai injects into it with SIP partly off). So the overview shows pictures of the windows (ScreenCaptureKit), scaled evenly, which keeps their proportions and shrinks text and controls with them. It needs the Screen Recording permission; without it `overview show` fails and macOS's prompt opens. What ScreenCaptureKit gives was measured (`macos-behaviour.md`, Window pictures).
- **The scene is decided, the drawing is done.** `OverviewScene` (ErwinCore) lays out the cards and each window in them from the rows, with the placements a slide brings in, so a parked workspace's windows show in their slots. The platform takes the pictures and draws: no picture crosses into the server. One port, since the pictures are only the overview's.
- **Loosened apart.** Each window shrinks around its own middle and moves away from its card's middle (`overview.shrink`, `overview.spread`), so the windows of a tight layout read as separate; a window never leaves its card. Only the windows are drawn, with each workspace's number below them: a card of its own (a wallpaper, a fill, a shadow) over the blurred wallpaper was a background on a background.
- **The overlay can't take the Mac with it.** A prototype once covered the screen above the Force Quit window from a process that could no longer exit (its main dispatch queue was blocked), and the Mac looked frozen. So: the overview's panels sit just below the menu bar, which stays visible, and far below Force Quit (layer 996, `macos-behaviour.md`, Window layers); nothing on the main thread waits while it is shown; Esc, a click on the background and any command that changes windows close it, apart from a workspace switch (below).
- **A camera zooming out of the current workspace.** One number, the progress, runs from 0 (the display as it is) to 1 (the overview shown), and everything drawn is a pure function of it (`OverviewZoom`): one transform on the row, which at 0 makes the current card cover the display, and each window going from its miniature to its loosened frame. The other cards keep their places in the row, so at 0 they wait off screen beside the current one, where their windows are parked, and come in through the display's edges as the camera zooms out, the far ones later and faster. The scale goes evenly in log scale, so each frame zooms out by the same factor. It replaced a zoom of the current card with the others fading in where they sat, which didn't read as zooming out. Each display's panel clips its own row, so nothing flies onto another display. The first and last frames are the screen as it is: the sharp wallpaper lies under the blurred one, which fades in. The blurred one is only blurred: it was dimmed too at first, by taking a little off every colour, which pushed the wallpaper's dark parts to black, and as it faded in over the sharp one that showed as the contrast changing.
- **One way to animate it: a display link.** Movement over time (the command's open, a close by Esc, a click or a number, a swipe settling) drives the progress frame by frame from the view's display link, along `OverviewMotion`: the whole way takes `animations.overview`, a shorter way its share of it, easing out. A Core Animation animation of the transform interpolates the matrix linearly and can't give the even zoom, and one path for the command and the gesture keeps them looking the same.
- **The zoom is timed by how far things move on screen** (`OverviewZoom.progress(from:to:share:)`), not by its progress. The scale goes evenly in log scale, so equal steps of progress move things on screen in proportion to the zoom: opening, about 80% of the way on screen was in the first 90 ms of 300, and it looked like a snap, while closing, where the zoom grows towards the end, looked even. A motion from rest (a command, Esc, a click) eases in and out on screen; one that goes on from a swipe eases out, as an ease-in would stall it (`OverviewMotion.Curve`). Ease-in-out, rather than the quadratic ease-out closing had before, was chosen on real windows: opening felt smoother, closing no worse.
- **The swipe follows the fingers**, like the sideways swipe: a swipe up opens the overview as far as the fingers have gone, a swipe down closes it, and on release it settles shown or hidden past half of `gestures.overview-distance` or on a flick, falling back otherwise (`OverviewSwipe`, with `Snap` and the sideways swipe's flick speed and minimum return). Its first frame must be the display as it is, so the overview shows only once the current workspaces' pictures are in, 60 to 100 ms after the swipe locks; where the fingers are then is its first frame and the rest of their way opens it the whole way (`LateStart`): catching up with them showed as a jump. If the fingers lift before then, the settle runs from the first frame and takes at least its share of the whole way from there (`OverviewMotion.starting(at:)`), not the time left where the fingers were, which could be none. A swipe up is a command, as `overview show` is; a command during a swipe closes it back out. The overview's own commands count during its swipe: `overview show` settles it shown, `hide` and `toggle` close it.
- **Pictures taken once, at full size.** When it opens, the overview takes every window at full size, the current workspaces' first and with their own shadow (so its first frame matches the screen, corners and shadows included), the others just after, and none again while it is shown. A window taken again just after a switch brought it back from its parking spot sometimes came out with its title bar but grey content: the app hadn't drawn into it yet. A full-size picture is what a zoom into its card needs, and taking it at the start means it never takes a window that has just moved.
- **Live pictures, off by default** (`overview.pictures = "live"`, #201), in a mode of their own: each way of getting the windows' pictures is an `OverviewPictureMode` (still, live), and `OverviewPictureSource` picks one per opening and keeps what all share (the session, early and stale pictures, stopping), so live can be taken out, or outlines added, as one type. The window's content says what is shown (a picture, a stream's frame), not which mode gave it. Each window is streamed (ScreenCaptureKit, 15 frames a second, one pixel per point) from the moment the overview is open, its stream's frames replacing the still picture it opened with; a window whose stream doesn't start keeps its picture. The first frame must still be the display as it is, so the overview opens with still pictures in every mode, and the streams start after. Off by default: streams show macOS's screen sharing item in the menu bar and cost a share of a core per window shown (`macos-behaviour.md`, Streaming windows). Streams are taken without macOS's shadow, and finding the window in each frame, as `WindowPicture` does once for a still picture, would scan every frame; so a live window gets a shadow drawn like macOS's, close enough at the zoom's ends. The panel is at `alphaValue` 0.999, whatever the pictures: macOS stops a window drawing when a window above draws over it opaquely, and the windows behind a fully opaque overview froze, live pictures' streams and the current workspace's windows a swipe scrolls behind it alike. At 0.99 they showed through, faintly; 0.999 is the slide panel's value, where they don't. Each window's latest frame is held until the next replaces it: released, its surface goes back to the stream's pool and could be drawn into while the card shows it.
- **The current workspace is highlighted, and the border is where the overview closes.** Each display's current card has a border. Pointing at a card and swiping down is what people reach for, but aimed at the card under the pointer, a swipe down surprised when the pointer merely rested there, since the middle of a display is often another workspace's card. So only a clear move selects: once the pointer has gone 24 points from where it was when the overview opened, the card under it is selected (`OverviewSelection`, hit tested as a click is, the fan's overshoot included); the border glides to it and it lifts, and nothing lifts before, so the lifted card and the bordered one are always the same. Off the cards the selection stays. A swipe down, `overview hide` and `toggle` close into the selected card; Esc and a click beside the cards cancel, back to the current workspaces, so there is a way out without pointing back. Hovering only selects: the workspace switches when the overview closes, so windows don't move behind it while the pointer wanders across cards. A swipe down switches to it as it begins, so its zoom closes into what is then the current card, and if it falls back the overview stays open on it, where the border already was. There is one selection across displays: selecting on another display puts the first display's border back on its current workspace. Anything else that moves the border (a typed number, `workspace focus`, a sideways swipe) switches for real and drops the selection, and the pointer must move clearly again from where it is; a sideways swipe starts from the selected card. Other commands still close into the current workspaces, as they did. The moves are watched only while the overview is on screen.
- **Moving between workspaces in the overview switches for real.** `erwin workspace focus` while the overview is shown switches at once behind it and moves the highlight, rather than closing it; a sideways swipe moves the current workspace of the display under the pointer, as outside the overview, its highlight following the fingers along the row (one card per `gestures.swipe-distance`) and settling on the nearest card or the next on a flick (`OverviewRowSwipe`); the workspace switches on release. So the overview stays a view of what is, and closing it shows the workspace the highlight is on. The keys stay with the overview, for Esc and the numbers, until it closes and hands them to the current workspace.
- **Many workspaces wrap onto lines** (`overview.wrap-at`, 4 by default). In one line, eight workspaces on a laptop display left cards of about 144 × 90 points; two lines of four make them more than twice as wide. The number of lines is the fewest that hold `wrap-at` each, the workspaces shared out evenly with the shorter lines on top (five lie as 2 and 3), so up to `wrap-at` keep the single row. Picking the arrangement that gives the largest cards was set aside: on a 16:10 display it puts three or four workspaces in a square, losing the row the workspaces are everywhere else. A number rather than a switch, so a wide display can take more on a line. The zoom needed nothing: it scales about one point in both directions.
- **The highlight never crosses the cards between lines.** From the end of a line it slides on past it, fading out by halfway, and fades in sliding in at the start of the next (`OverviewScene.Row.highlight(at:)`): interpolating the two cards' frames went diagonally across the overview. A switch by `workspace focus` follows the same rule (`OverviewHighlightMove`): it glides along a line, hops the way a swipe goes to the next card on another line, and elsewhere fades out and in where the cards are.
- **The swipe in the overview goes round**, from the last workspace to the first and back, as `workspace focus next` does; with the slide out and in, the way round looks like a line break. The sideways swipe outside the overview still gives a little at the ends: going round there would slide every workspace's windows across the display.
- **A pick switches without a slide.** The zoom into the card is the switch, so the windows jump to their places behind the overview (`switchWorkspace(instantly:)`): a slide would go on in the open after a swipe down's short settle had ended.
- **Outlines without the permission, or chosen** (`overview.pictures = "outlines"`, #204). Without Screen Recording the overview still opens: each window is an outline at its place with its app's icon (`NSRunningApplication` gives it without the permission), over the wallpaper read from its file (`NSWorkspace.desktopImageURL`), as a third `OverviewPictureMode`. The setting is what the user asks for, and the permission can only bring it down to outlines (`OverviewPictures.permitted`); the controller decides this, and whether to ask (`wantsPermission`: never with `"outlines"`, so someone who doesn't want the prompt sets it), so the presenter no longer fails. `overview show` says why there are no pictures, since a bound key otherwise shows outlines without a reason. Outlines can't make the zoom's first frame the display as it is, so the overview fades in with the progress as it zooms out, and out as it zooms into a card. A window whose still picture can't be taken shows its outline, and a display whose wallpaper can't be taken gets the one from its file (#219): `StillPictureMode` falls back on `OutlinePictureMode`, so live pictures do too. Taking pictures can fail with the permission granted as far as erwind knows: `CGPreflightScreenCaptureAccess` keeps its answer for the life of the process, so the permission taken away under a running erwind left a black overview with no windows (`macos-behaviour.md`, Window pictures). When a current workspace's window is an outline, or a wallpaper comes from its file, the zoom's first frame isn't the display as it is, so the overview fades in as with outlines; whether to fade is said by the opening each mode takes, no longer by the mode. A late outline doesn't replace a live window's stream, as a late picture doesn't. macOS is asked once the overview has closed, and its prompt is raised in front (`PermissionPrompt`): asked as it opened, the prompt opened under the overview's panel and the window focused as it closed covered it (`macos-behaviour.md`, Window pictures). The controller still decides to ask as the overview opens; the presenter holds the request until its panels have gone, so every way of closing it asks, after the focus has gone back.
- **A swipe up shows it, a swipe down hides it**, with the swipe `gestures.overview` names (a sideways one: left shows it, right hides it). It is off by default: with macOS's default trackpad settings, Mission Control takes the same swipe up, and turning the overview's swipe on by itself would open both (found in review). Once it is on, a swipe without the Screen Recording permission opens the outlines and asks for the permission, as `overview show` does: the user turned the swipe on, so the prompt isn't one nobody asked for, and the setting, not the input, decides whether erwind asks (#204). `SwipeRecognizer` already tells a vertical contact from a sideways one; such a contact is now a swipe up or down, followed from the moment it locks as the sideways one is, once the fingers have gone clearly up or down (twice as far as sideways), so a sideways swipe that starts with a little drift stays sideways. The gesture tap only listens, so macOS's Mission Control (and App Exposé) take the same swipe unless set to four fingers or off: the docs say so, as they do for the sideways swipe and Spaces.
- **It is an interaction.** While it is shown or swiped open or closed, `Interaction` holds it (`showingOverview`, with the sideways swipe in it while one runs, and `swipingOverview`), so focus follows mouse, the gap cursor, drags and the sideways swipe of the windows stay still (each needs an idle interaction), and a command ends it as it ends a slide.
- **The overview follows the axis.** On the vertical axis a display's workspaces show as one column, top to bottom, so the order reads the way it is travelled, and a swipe up or down moves the border (`SwipeRoute` routes a swipe along the axis to the overview's border while it is shown; across the vertical axis it does nothing). The number goes beside each card, not below, to keep the cards' height, which a column is short of. A fixed `overview.column-length` (3) keeps the cards large: a display with more scrolls the column. The scroll follows from the border's position alone (`OverviewColumnScroll`): the border's card in the middle, stopping at either end. So it has no state and no input of its own, follows the fingers during a swipe, and going round from the last card takes it back to the top. It follows the current workspace and a swipe, not the pointer's selection: scrolling to a hovered card moves the cards under a still pointer, and each small move then selects the next card, running the column to its end. Closing into a card keeps the column where it is if the card is in view. The axis reaches the layout through `OverviewStyle`, built from the whole config, and the swipe through `SwipeRoute`; the overview's swipe there takes other fingers (`gestures.overview`).
- **A strip card shows the whole strip, on the vertical axis.** The overview is the one place to see what is out of view, so a strip card holds every window of its strip, those out of view at their places beside it. The card stays the view, so the border marks what is in view and the zoom into it is the display as it will be; the card isn't made wider, which would size it unlike the others. The column has width to spare, so the strip reaches out to a margin at either side of the display (`OverviewLayout.reach`), the same on both sides since the card is centred, and fades out over its last stretch (a gradient mask) rather than being cut, which read as the strip's end. Every card's number moves into the left margin, so the numbers stay one column whatever reaches beside them. On the horizontal axis the cards stand too close for any of this. A strip window rests where it is across, spread only up or down, so a scroll moves each window to where the refreshed scene puts it, without a jump.
- **A sideways swipe in the overview scrolls the bordered strip, for real.** `SwipeRoute` sends a sideways swipe on the vertical axis to the view of the card with the border (the selection, or the current card), and `OverviewViewSwipe` scrolls that workspace's real view: the windows slide under the fixed border and settle on a column as outside the overview, so the overview closes into what the swipe left, and for the current workspace the windows behind the overview move with it. Scrolling the workspace's own view, not a picture of it, keeps one owner of where the view is. The selection stays where it is.

## Menu bar

- **Indicators get a snapshot.** The server hands every menu bar item an `IndicatorSnapshot`
  through the `Indicator` protocol whenever it changes; the items live in `ErwinIndicators` and
  redraw only when what they show changed. Menu items send ordinary `Request`s, so the menu behaves
  exactly like the CLI.
- **The workspace map** fills the status item's height; the current workspace is bright and the
  others dimmed, the focused window light blue. Each window shows its app's icon, or an SF Symbol
  or Nerd Font glyph from `apps.<app>.icon` (app icons are too detailed at this size). Every
  thumbnail is 16:10, whatever the display's shape: the map shows the focused display's row, and
  thumbnails shaped like each display made the item change width (3 points per workspace between
  a 5:3 and a 16:9 display) whenever focus crossed to the other display.
- **Floating windows on the map** are drawn with their frame on the display scaled into the
  thumbnail, by the same rule as the overview's cards
  (`Workspace.shownFloatingPlacements`): where the window is now on the workspace in view, where
  it comes back to on the others. A floating window moves without the workspaces changing, so a
  move of one on the workspace in view updates the snapshot; the map redraws only when the move
  shows in whole points of the thumbnail, and moves of tiled windows don't touch it. The map
  shows where windows rest, never the steps of erwind's own motion. The running motion says where
  that is: a window the slide moves is where the slide leaves it, one a swipe moves is where its
  workspace remembered it as the swipe began, any other where it is. On the workspace in view, a
  window still parked is about to slide in, so it is where it comes back to. Without that, the
  miniatures slid inside their thumbnails with every workspace switch. A flag for "a slide or a
  swipe runs" was tried first and was wrong: retiles, swaps, drops and strip scrolls run as slides
  too, without the floating frames remembered, so a floating window moved by hand jumped back on
  the map during a swap.
- **The map stacks windows as the screen does.** A floating window behind a tiled one is hidden
  by it on the map, so the map draws each thumbnail back to front in the window server's order
  (`WindowStacking.appWindowsFrontToBack`), with the focused window last as before. Each window
  clears what is beneath it before it is filled: the label colours are translucent, and a
  covered window and its app icon showed through. Reading the window list costs about 0.6 ms, so
  the order is read only while a floating window shows on the row, and a move of one keeps the
  last order: a move doesn't restack, and the click that raises a window also focuses it, which
  changes the workspaces and reads the order again.

## Configuration and running

- **`~/.config/erwin/erwin.toml`**, optional (`ERWIN_CONFIG` overrides it). A small built-in TOML
  parser supports what the config needs and rejects the rest with an error; no dependency. Unknown
  keys are errors. A broken file at startup logs the error and uses the defaults; a broken file on
  `config reload` is an error and keeps the current settings.
- **erwind writes the sample config when there is none**, as it starts, at the path it reads;
  `config edit` and the menu's Open config do the same. Not at install time: Homebrew runs a
  formula's install steps in a sandbox that can't write to `~`. It never replaces a file, even an
  empty one. The text is `docs/erwin.toml` itself, built in with SwiftPM's `embedInCode` through a
  symlink in `Sources/ErwinConfig/Sample/` (no resource bundle to install beside the binary), so
  the file written can't fall behind the sample, and the sample holds only defaults
  (`ConfigSampleTests`), so writing it changes no setting.
- **`erwin config set` lasts for the running erwind only.** It is for trying a setting out; the
  file stays the one place settings are kept, so `config reload`, `stop` and `restart` drop what
  `set` changed (the handed-over state holds no config). `set` changes the key in the config's
  TOML document and parses the whole document again, rather than running the one setting's
  reader, so the checks between settings (an app's workspace against the displays' lists) and the
  error messages are exactly the file's. A word without quotes is a string, so
  `layouts.default tall` needs no shell quoting. `erwin status` lists what `set` changed.
- **erwind reloads the config when its file is saved.** The watch is in erwind, not in
  `config edit`, so every way of editing applies on save: the terminal, the menu's Open config, a
  GUI editor, a `git pull` of dotfiles. `MacConfigFileWatch` watches the file's folder with
  FSEvents, not the file: most editors save by writing a new file and renaming it over the old
  one, which a watch on the old file loses. A symlinked config is watched where it points too.
  `ConfigWatching` waits until the file has been quiet for 150 ms, since a save is several writes,
  and reloads only when the file reads differently from the last time (`ConfigLoad` compared): a
  save without an edit, or a `touch`, keeps what `config set` changed. A broken save is a reload
  of a broken file: the settings stay and the notice is posted.
- **`erwin config edit` edits in the terminal it runs in, or asks erwind.** A terminal editor
  (`$VISUAL`, `$EDITOR`) needs a terminal, which only the client has, so in one the client runs it
  in the foreground on the file erwind reads (from `status`), and reloads after if the file changed,
  for what the reload prints (erwind applied each save already). From a hotkey there
  is no terminal, so the client sends `configEdit` and erwind opens the file as the menu's Open
  config does; the menu sends the same request, so the two can't drift apart. Opening an editor is
  platform code, so erwind hands it to `CommandRouter` as a closure rather than ErwinServer
  reaching for it.
- **Open config guesses the editor and the terminal, so it needs no setting.** It's the first thing
  a new user does with erwin, before they've set anything. `$VISUAL` or `$EDITOR` says which
  editor; without them, a terminal editor no one has without installing it (`nvim`, `hx`, `micro`,
  `kak`, in `EditorLookup`; not emacs, as the Emacs.app cask's `emacs` opens a window of its own).
  vim, vi and nano aren't looked for: macOS ships them, so they say nothing, and someone who never
  chose vim would be left in it. A known editor with windows of its own runs without a terminal.
  macOS has no default terminal, so the guess goes from the strongest sign to the weakest: the app
  that opens `.command` scripts, when it is a known terminal other than Terminal.app (only a choice
  the user made changes it; an unknown handler is often an editor set to show scripts), a known
  terminal that runs, one that is installed, Terminal.app. A terminal that runs `.command` files is
  given one, the others their own arguments for a command (`EditorLaunch`, `TerminalApp`); both go
  through `open`, not AppleScript, so no Automation permission is asked for. The window is titled
  after the editor and the file (`--title=`, or the title escape in the script), as it would
  otherwise say only the shell. The editor runs in the user's login shell for their `PATH`, with
  the path quoted into the command rather than passed as `$1`, which fish doesn't read.
  `editor.command` overrides it all.
- **One rule for where a setting goes.** Feature sections hold global settings (`[gaps]`,
  `[mouse]`, one section per menu bar item under `[indicators]`); tables keyed by a thing hold the
  settings of that thing (`[apps."<app>"]`, `[displays.<n>]`). So every setting has one dotted
  path (`indicators.map.enabled`), which the file, the manual and `erwin config get|set` share,
  and a new setting for one item, app or display has an obvious home.
- **`erwin start`** spawns the `erwind` next to `erwin`, detached, with its output in
  `~/.erwin/erwin.log`. The terminal stays the process responsible for Accessibility, so rebuilds
  need no new grant. A LaunchAgent would need its own grant and a stable code signature, so
  `service install` is left for later. Started by LaunchServices (`open`, a login item), erwind's
  output goes to /dev/null, so then erwind opens the log itself (`LogFile`); a terminal or a pipe
  keeps its output.
- **erwind as an app of its own, when signed.** A `Erwin.app` next to `erwin` (`Info.plist` from
  `packaging/`, built by `devtools/make-app`) is launched with `open -n -g`, so launchd starts it
  and it holds its own Accessibility grant, under the bundle ID and signature, not the path
  (`macos-behaviour.md`, "erwind as an app of its own"); `-g` keeps the focus where it is. `make`
  builds it only with `SIGN_ID`: an ad-hoc signature is the code's hash, so every build would need
  the grant again, and until a restart onto a new build puts windows back first, a restart would
  leave them parked meanwhile. Without `SIGN_ID`, an old bundle is removed and the bare erwind runs
  under the terminal's grant. Development builds use the bundle ID `….erwin.dev`, so their grant
  and an installed erwind's don't collide. `open` passes no environment, so the client hands on
  `ERWIN_SOCKET` and what a spawned erwind inherited and uses (`ERWIN_CONFIG`, `PATH`, `EDITOR`,
  `VISUAL`). The running erwind names its app in `status` (`appName`), by its file name as System
  Settings lists it, so the advice names what to turn on.
- **A restart onto an erwind under another grant puts the windows back and still hands over.**
  The new erwind may not have its grant yet and couldn't move parked windows until it does, so
  windows waiting parked meanwhile would look lost. The old one (SIGUSR2,
  `handOver(puttingWindowsBack:)`) restores every original frame, as `stop` does, and writes the
  same state; the new one, once granted, tiles the current workspaces and parks the windows of the
  others that are in view (`parkHandedOverWindows`; after an ordinary hand-over none are, so
  nothing moves). `ServerStatus.putsWindowsBackOnHandOver` says an erwind knows SIGUSR2: an older
  one would die of it without cleaning up, so it gets SIGTERM. Which restart needs it is, for
  now, one from another place (the bare erwind and the app, two copies of the app); comparing the
  grants themselves (the designated requirement) is next.
- **An installed Erwin.app is signed ad hoc without a certificate, and `restart` deals with the
  stale entry.** `make install` bundles a release either way (development builds only when
  signed, as each build would need the grant again); `make-app` marks an ad-hoc bundle
  (`ErwinSignedAdHoc`). `restart` onto another build of the same ad-hoc app (`appBundleID` and
  `appBuild` in `status` against the new `Info.plist`) puts the windows back and hands over
  (SIGUSR2), then resets the entry with `tccutil` once the old erwind has quit: its switch stays
  on but no longer works, and toggling doesn't fix it (measured). Which signature a build has is
  read from that key, not from the code signature itself: `make-app` knows, and reading the
  designated requirement would need the Security framework for the same answer.
- **An installed Erwin.app runs from a copy in `~/Applications`, which `erwin` makes.** Spotlight
  finds a real app there, not one under Homebrew's Cellar, nor a symlink, and shows a Finder alias
  as "alias" (`macos-behaviour.md`, "erwind as an app of its own"), while a formula can't install
  outside its prefix. So `erwin start` and `restart` copy the release next to `erwin` into
  `~/Applications` when the copy is missing or another build, and launch the copy; the path stays
  the same across updates, so they hand over. The copy is staged beside it before `restart` stops
  the old erwind (a failing copy then stops nothing) and swapped in atomically once it has quit;
  if the swap fails, the copy that was there runs, so a hand-over always has a successor. A
  build stamp in `CFBundleVersion` tells builds apart (between releases every build has the same
  version), and `ErwinInstallsInApplications` marks a release: a development build runs where it
  was built, so it never replaces the installed app.
- **`erwin start` checks that erwind can reach the windows** (`WindowAccess`). A grant can look
  fine and not work: after a restart of the Mac or a new login, a stale entry left erwind
  tracking no windows while `status` said `tiling on`. Before tracking, erwind needs
  `AXIsProcessTrusted()`, an unlocked screen, and one Accessibility read (the focused app,
  through the system-wide element) that macOS doesn't refuse; until then it waits, as for a
  missing permission, and starts on its own once all three hold, so no event tap is alive while
  the grant is broken. Once tracking, it compares its windows with the window server's
  (`CGWindowListCopyWindowInfo`, which needs no permission): seeing none of the on-screen windows
  of regular apps is reported, not acted on, since stopping would only start again at the next
  check. `status` carries the verdict; `start` and `restart` wait for apps still being retried
  (up to 4 s) and exit 1 with the fix for a verdict that needs one, leaving erwind running. A
  locked screen is a note: erwind starts once it is unlocked. The check runs in erwind, not in
  the client before it spawns erwind: what matters is what the running erwind sees.
- **`erwin restart` keeps windows in place, and every start carries on from the last stop**:
  erwind writes its workspaces to
  `~/.erwin/erwin.state.json` (version 3: a row per display, and each workspace's `LayoutStates`
  as one value, so a new layout or a new piece of layout state needs no change to the file's
  format) and exits without moving anything; the next one matches windows by `CGWindowID` and
  carries on. erwind also writes it while it runs (`StateSaving`): 2 s after a change to the
  model, so a burst of changes makes one write; put off while a slide, swipe, drag or the overview
  moves windows away from where the model puts them; skipped when nothing changed since the last write
  that succeeded; and while the screen is locked, when macOS lists no windows, retried every 2 s.
  A crash or `kill -9` then loses the last two seconds, or a drag or the overview under way. A
  stop and a hand-over write whatever the last write was, so the file says when. `stop` and Quit write the same file before
  putting the windows back, and an erwind
  still waiting for permission writes back the state it was handed, so no detour between two
  erwinds (a grant not seen, a stop and a start, a quit) loses the workspaces. The file is never
  removed: it names the boot it was written in (`SavedState.bootSession`,
  `kern.bootsessionuuid`, which unlike the boot time doesn't move with the clock), since
  window IDs never repeat within a boot and start again after a reboot (`macos-behaviour.md`,
  Window IDs). In the same boot windows are matched by ID. In another, no ID means anything: a
  window is found by its app (`WindowMatch`), only when the app has exactly one window in the
  file and one standard window now (which window is which can't be told without titles, which are
  never matched on), and `SavedState.carriedOver` rewrites the file to the current IDs (each workspace keeping its windows, their order, its focus and its layout; the layout's state, floating frames and the strip's view start afresh: they matter less than where the windows are, and carrying them over meant redoing what closing a window does to them) and drops
  every other window, so an ID that only coincides with an old one is never taken for it. By app
  is not tried within a boot: IDs aren't reused there, so a saved window not found is gone. The one window of an app that has none yet (the apps of a login open their windows over minutes) is waited for by its app (`LateWindows`, `WindowMatch.waitingByApp`), 3 minutes from the start, and then the app's window is new. An app with a window now that wasn't matched (it has several) isn't waited for: its windows are there already. A written state doesn't carry the slots still waiting, so a restart in that time forgets them. Every start posts what it took over (`RestoreSummary`, key `start`); a bare erwind logs it, and so does a start once the Accessibility permission is back, which the user didn't ask for. Where
  a matched window was before erwind first moved it is not kept, it was another window's frame. An
  erwind waiting for permission leaves another boot's file as it is, since the store would stamp
  it as this boot's. A file without a boot time is an older erwind's hand-over, read for a minute. A
  start marks the time it spends applying the file (`RestoreGuard`), until its late windows have
  had time to appear: a start that finds the mark removes the file and posts a notice, since a
  state that crashed erwind would crash every start after it. A file that can't be removed keeps
  the mark, so it stays unread. A window not there yet (its app answers late, or the screen is locked and macOS
  shows no windows) gets its workspace, its place in the order, its float and its original frame
  back when it appears (`LateWindows`), if it is the same app's: the file names each window's
  process ID, which a restart doesn't change. `status` warns when the binary on disk is newer
  than the running one.

## Testing

- **Three layers, a pyramid** (`testing-strategy.md`): unit tests for one decision, scenario tests
  for the whole server on fakes, and an end-to-end catalogue on real windows. Each has its own
  place and command (`make test-unit`, `make test-scenario`), and a test goes at the lowest layer
  where its bug could show. Before the split, about 400 tests of the whole server sat among the
  unit tests, named after controllers, and nothing said which kind a test was.
- **A scenario reads as context, input, what the user sees.** `Scenario` places windows on
  workspaces directly instead of replaying commands, gives one input in the words of the user documentation, and
  reads lists, frames and focus. It never calls into the manager or a controller, so the inside
  can be restructured without touching it. Scenario tests sit in `ErwinScenarioTests/<Feature>/`,
  named after the behaviour, since a behaviour crosses controllers.
- **Expected values don't come from the code under test**: a frame is a literal or a region worked
  out from the display, never the layout's own result. No golden files.
- **The end-to-end catalogue says what to run, not what ran.** A tick that something worked once
  protects no release, so the catalogue has ids and no ticks, and each run is kept in
  `test-runs/`. A row is there only for what macOS decides; its logic has a scenario test.
- **Automate as much as possible.** A manual check is skipped when time is short and judged
  differently each time, so a row needs a person only when macOS gives no way to post its input
  or read its result back.
- **End-to-end runs belong in a macOS virtual machine.** Only the socket keeps a second erwind out,
  so a test erwind beside the developer's would tile the same windows, and rows that stop erwind
  or turn tiling off act on every window on screen. In a VM nothing reaches the machine in use,
  and switching the Accessibility grant off can't freeze it. Not built yet; `macos-vm.md` has
  how to run one by hand and what was measured in it.
- **CI runs only when asked.** `make check` in CI needs a hosted macOS runner, and a pull request
  often waited a long time in the queue for one, although the pre-commit hook had already run the
  same checks on every commit. So the job runs on a pull request labelled `run-check` or when
  started by hand, and is skipped otherwise. It stays a required status: a skipped job counts as
  passed, so nothing waits, and a run that was asked for must pass before the merge.

## Releases

- **MIT license**: short, permissive, and usual for macOS tools.
- **SemVer, from `0.1.0`** (tag `v<version>`). Before 1.0 a minor version may change the CLI,
  the config file and the wire format, and `CHANGELOG.md` says how. One constant, `ErwinVersion`
  in `ErwinRuntime`, holds the version.
- **Releases ship as source**, installed with `make install`. A prebuilt binary needs a Developer
  ID and notarization to get past Gatekeeper, and an unsigned or ad-hoc-signed one loses its
  Accessibility grant on every update.
- **A Homebrew tap that builds from source** (`dhansmair/homebrew-tap`). The formula builds the
  binaries and an ad-hoc signed `Erwin.app` into `libexec`, and links only `erwin` into `bin`:
  `erwin` finds the app next to its own binary once the symlink is resolved, and an app in `bin`
  would be linked into Homebrew's `bin` too. `erwin@<version>` stays at one release, keg-only as
  Homebrew wants a versioned formula.
- **A pushed tag makes the release.** `.github/workflows/release.yml` runs on a tag `v<version>`:
  `devtools/release-notes` refuses a tag whose version isn't `ErwinVersion`'s or whose
  `CHANGELOG.md` entry is missing or still `(unreleased)`, the release is built, and the GitHub
  release gets that entry as its notes. So a release is a commit that sets the version and dates
  its entry, merged, then `git tag v<version> && git push origin v<version>`. A tag
  `v<version>-<suffix>` (`v0.2.0-pre`) makes a GitHub pre-release of that version, to try a
  release before dating it: its entry may still be `(unreleased)`, and the build still reports
  plain `<version>`, which `ErwinVersionTests` keeps to `x.y.z`. A release, not a pre-release,
  then points the formula at the tag's source archive and adds `erwin@<version>`, a formula that
  stays at that version (`devtools/update-tap`), with a token
  in the secret `HOMEBREW_TAP_TOKEN` that can write to the tap only; without it the formula stays
  as it is.
- **The history was squashed before the repository went public**: it named the developer's own
  setup in commit messages and old devdocs. The rule against that is in `CLAUDE.md`.
- **`CLAUDE.md`, `.claude/` and `devtools/` are published**: they are the honest record of how
  erwin is built.
- **Open issues are GitHub issues**, labelled `bug`, `limitation`, `enhancement`, `question`,
  `unchecked` (seen or suspected, not confirmed) and `strip`. The issue holds the details, and
  the issues are the only list of them: no page in the repository lists them again. Two such
  pages, one for developers and one for users, drifted from the issues in both directions (closed
  issues still listed, open ones missing), so they were dropped. Limits that come from the design
  and will stay are facts users need, so they are in the documentation (Limitations), without issue numbers.
- **Before every release**, the whole of `testing-catalogue.md` runs on real windows, and the run is
  written to `test-runs/<version>.md`: every row passes, is skipped for want of its setup, or links
  the known issue it fails with. A tick that something once worked says nothing about the build
  being released, so the catalogue has no ticks, and the runs are kept instead. Then the tree and
  the commit messages since the last release are read for anything about a personal setup (no hook
  checks it).

## Diagnostics

- **`erwin debug at` and the real code share one decision.** Whether a press with the modifier
  grabs and whether focus follows the pointer are one pure function (`PointerCheck`) that returns
  the window or the reason for refusing it, so the diagnosis can't drift from what erwind does.
  The client sends the point (the pointer's, from `CGEvent`, if none is given).
- **`erwin debug windows` only reports.** It reads every window afresh and shows where erwind's
  picture differs; fixing drift on each sync waits until it shows what drifts and how often.
- **The log is the file erwind already writes**, `~/.erwin/erwin.log`, by level (`log.level`,
  default `warning`): nothing grows in memory, `erwin logs` watches it, and it starts empty at each
  start. Writes are plain and synchronous (a write to a regular file only copies into the page
  cache), and lines below the level aren't built (`@autoclosure`). The `debug` commands' output
  may change in any release.
- **`erwin logs` runs `tail -F` on that file**, and streams nothing over the socket: the file
  already is the live output, it can be read while erwind is down or after a crash, and it holds
  macOS's own lines too. The socket's one request, one reply would need a streaming mode for
  nothing more. It follows only in a terminal, so a script doesn't wait forever. `--level` is
  `config set log.level` and isn't undone on exit: that would take a client that stays alive to
  catch Ctrl-C, and a killed one would leave the level set anyway.

## Homepage and documentation site

`site/` is a Hugo site, built and published to GitHub Pages by `.github/workflows/pages.yml` (the repository's Pages source is set to "GitHub Actions" by hand, once). The homepage is the documentation's front page: the theme's page, with the documentation's menu and search on the left, and the landing page as its content (`layouts/_partials/landing.html` with `static/style.css`, whose rules are all under `.landing` so that neither stylesheet restyles the other's part). Its head (the full title, the Open Graph image's size, the JSON-LD) comes from `layouts/_partials/docs/inject/head.html` and `content/_index.md`. The documentation is `content/docs/`, shown by the hugo-book theme, a git submodule in `site/themes/hugo-book` pinned to a commit. A submodule rather than a copy or a Hugo module: a copy put about 8,000 lines and 5 MB of someone else's files into the repository and into the review, and Hugo modules would need Go. Only work on the site needs the theme (`git submodule update --init`, and `submodules: true` in the Pages workflow's checkout): the Swift build, the tests and the pre-commit hooks never read it. Without it Hugo builds a site without the documentation and says nothing, so the Pages workflow checks for the theme before it builds. A check in a template can't do it: Hugo renders a page through the theme's base template, and without the theme there is none to run it. To update it, check out a newer commit in the submodule and commit the new pointer, reading upstream's changes, which the diff doesn't show. Changes to the theme go in `site/layouts/`, which Hugo uses before the theme's files, so the submodule stays upstream's. Hugo, rather than a static page and the Markdown on GitHub, gives the documentation a menu, search and pages that link to each other, while the files stay Markdown. The user documentation lives only there; `docs/` keeps just the sample config, `docs/erwin.toml`, which erwind builds in. The workflow pins the Hugo version; the theme needs Hugo's standard edition, not the extended one.

The Layouts page shows each layout as a small animation of windows 1 to 5 opening, numbered in list order (`{{< layout-demo tall >}}`): pure CSS, like the homepage's, with each window's keyframes written by `devtools/layout-demos` from the layouts' rules as that page states them, and checked in pre-commit. Its stylesheet loads only on a page that uses the shortcode. The Features page has scenes in the same style (`{{< feature-demo swipe >}}`, `resize` and `overview`), written by `devtools/feature-demos`: a feature isn't a rule a script can compute, so each scene is a list of timed moves, and the script writes both its keyframes and its markup, captions included, so they can't drift apart. Nothing checks a scene against what erwin does, so each stays simple enough to check against its section by eye. The overview's scene is a camera over a world of workspace cards, the world's transform zooming between one card filling the screen and the whole row; the world is laid out at full size and shrunk for the overview, since a browser draws a small layer blurred when it scales it up.

The homepage's demo plays erwin's model on a drawn display, not a recording: terminals open, are resized, change focus, swap, go to grid and full, slide to another workspace and back, and close, with a caption naming the command behind each step. The animation is pure CSS, so the page has no build and nothing to load; the one script sets the menu bar clock to the visitor's time. Every step moves percentages in a dozen `@keyframes` blocks (one per window, the captions, the slide and each window's focus), so `devtools/site-keyframes` writes them from one step table and checks it: each frame names a slot, moves don't overlap, and the loop ends where it starts. Its `--check` runs in pre-commit on changes to `site/`. Windows move by `left`, `top`, `width` and `height`, which costs a layout per frame; a page with four small boxes doesn't need the transform-only version.

## Considered and dropped

- **Focusing a workspace after its slide has started.** The focus call runs right after a slide
  starts and delays its first frame by 6–19 ms (the cost line's "first after"): latency, not
  stutter. Focusing later would send what is typed right after a switch to the window that just
  slid away.
- **Reading the focus from macOS before each command**, instead of trusting the focus
  notifications. It would cover any missed notification, but every command would then wait on
  the frontmost app (a hung app stalls each command until the Accessibility timeout), the focus
  would change along two paths that must agree (a read can lag erwind's own focus call), and it
  would hide why a notification went missing. `erwin debug windows` reads the focus afresh and
  shows a missed one instead; revisit if it keeps finding them.
- **Pacing a resize from the start of each step** (as swipes are): with several neighbours, the
  writes of a step fill the interval, their echoes pile up, and the divider lags the pointer.
- **One clock for all motion.** In production the `Animator` and the pacing (`Throttle`,
  `Debounce`) run on the same continuous clock already; the tests give them separate fake clocks
  so they can drive a slide and a debounce independently, and merging them would rewrite that
  logic for nothing at run time.
- **Splitting `Interaction` into sessions and timing.** The enum already makes two motions at
  once impossible to write, and each case pairs a session with its own pacing on purpose (a
  swipe's throttle, a drag's pending frame); two parallel enums would have to be kept in step.
- **Moving every `extension WindowManager` into `Manager/`** so a SwiftLint rule could forbid
  them elsewhere: what remains in the feature folders is each feature's input handling and
  pacing, which belongs with its controller. SwiftLint checks the rules that matter instead: one
  writer to macOS, and controllers that never reach the manager.
- **`PointerInput` as three protocols** (the events, what to watch, the capture decision): each
  would have the same two implementations, the system's and the test fake. One protocol with a
  single `watch(_:)` and a `canCapture` property is narrow enough.
- **A vertical slide of the windows**: macOS clamps windows at the top and bottom of the screen.
  Pictures of them slide vertically on the vertical axis instead (`workspaces.axis`).
- **Private WindowServer API**: needs SIP off.
- **A `Scrollable` protocol** for swipes: it would have one implementation per case; an enum is
  enough (`SwipeTarget`). `ScrollingLayout` is a different thing: what a layout answers about its
  view.
- More in `REFACTORING.md` under "Considered and not worth it".
