# Strip concept: fitting the strip into erwin's model

> **Working document**, under discussion (#279). Decisions taken so far are marked **Decided**;
> the rest is open. Once everything is settled, the decisions move to `design.md` and this file
> goes away.
>
> The discussion goes on in `workspace-model.md`, which looks for one model for both axes and the
> strip.

## The question

The strip layout (`strip-layout.md`) works, but it doesn't fit the rest of erwin's concepts. The
user documentation has to make exceptions for it, and in several places the mental model breaks:

- A sideways swipe switches workspaces, except on a strip workspace, where it scrolls the strip
  and never leaves it. Leaving takes `erwin workspace focus`.
- An empty strip workspace can't be left by swipe at all (#40).
- "Parked" means two things: a window of a workspace that isn't on screen, and a window of the
  strip on screen that is out of the view. The mechanism is the same, but the concepts aren't.
- The map in the menu bar shows only the windows in a strip's view, cut off at the edge. The
  overview shows the strip the same way.
- `window shrink` and `grow` only mean something in the strip. (`layout ratio` only means something in `tall`,
  so there is a precedent for this.)
- niri and PaperWM, where the strip comes from, put workspaces one **above** the other, so
  sideways always means "within the workspace" and up and down always means "between workspaces".
  erwin puts them side by side because macOS won't let a window leave through the top or bottom of
  the screen, not because that is the better model.

## The core observation

erwin has two kinds of movement:

1. **Between workspaces**: one page of the display's row replaces another.
2. **Within a workspace**: the view moves along content that is wider than the display. Only the
   strip has such content.

Today both lie on the horizontal axis and compete for the same swipe. Almost every point above
follows from that. The rest of the model doesn't conflict with anything:

- The tiling model doesn't care about direction. A display's workspaces are an ordered list, and
  a workspace's windows are an ordered list.
- The commands don't care either. `workspace focus next|prev|<n>`, `window focus next|prev` and
  `move-to-workspace next` name an order, never a direction.
- Parking doesn't care. Windows wait at the right (or left) edge whichever way the picture
  slides. Since the overlay (#25, prototype in #274), the direction of the animation no longer has
  to match the direction the windows really move.

So the question is mostly about **geometry and input**: which axis is which, what a gesture
means, and what the overview and the menu bar draw. It isn't about the model.

## The constraints

| Fact | Where | What it means here |
|---|---|---|
| Windows can't leave through the top or bottom of a display. | `macos-behaviour.md`, `Parking` | Moving real windows vertically is impossible. A vertical slide needs pictures. |
| The overlay animates pictures and moves the real windows underneath it in one jump. | #25, #274 | A vertical slide is possible, but **only with Screen Recording permission**. |
| Without pictures, a switch on a display with a neighbour beside it is already instant. | `design.md` | Instant is an existing fallback, not a new one. |
| A vertical 3-finger swipe opens and closes the overview (`gestures.overview`). Mission Control and App Exposé use the same swipe by default. | `design.md`, Overview | Vertical workspace swipes would compete with the overview gesture. |
| The overview lays out a row of cards per display and wraps onto lines (`overview.wrap-at`). | `design.md`, Overview | The overview has an axis too. |
| The menu bar is one line, 22 points high. | | A vertical map doesn't fit there. |
| The strip is used daily on workspaces that sit side by side. | | Whatever we decide has to leave a way to keep working like today. |

## What makes it consistent

Each option is judged against these criteria. They're numbered so the decisions can refer to them.

- **C1, one meaning per input.** A gesture or a command does the same thing on every workspace,
  whatever its layout.
- **C2, layouts are local, navigation is global.** A layout decides how windows lie inside a
  workspace. It never changes how you get from one workspace to another.
- **C3, the picture matches the geometry.** Slides, swipes and the overview show the workspaces
  where the model says they are. (The menu bar is an index, see D7.)
- **C4, one name per concept.**
- **C5, it degrades gracefully.** Without Screen Recording permission, erwin still works and
  still makes sense.
- **C6, it keeps what works.** Today's horizontal setup stays fully usable.

Today's strip breaks C1 and C2 (the swipe), C4 ("parked") and, in part, C3 (the strip in the
overview).

## The decisions

### D1. Which axis do a display's workspaces lie on?

| Option | Pros | Cons |
|---|---|---|
| **a. Horizontal, as now** | No permission needed (C5). Nothing to build. Real windows slide. | The strip has to share the horizontal axis with the workspaces, so C1 and C2 stay broken (see D3). |
| **b. Vertical, always** | Sideways belongs to the workspace and up and down to the row, so C1 and C2 hold for every layout. Same model as niri and PaperWM. | Without the permission, switches are instant (C5 weak). Breaks C6. Contradicts what erwin set out to be ("side by side, like pages"). |
| **c. A setting: horizontal or vertical** | Keeps C6. The vertical setting gets b's consistency. The setting only changes presentation (D9), so it's cheap in the model. | Two worlds to document and test. Every axis-dependent part (slide, swipe, overview, carry) has two variants. |
| **d. Derived: vertical as soon as a display has a strip workspace** | Nothing to configure. | Magic: setting one layout changes how every workspace of the display moves. Breaks C2 head-on. |

**Decided: c.** The axis is a navigation decision, and this keeps it separate from the layouts.
The strip is the reason to build it, but the axis is the more general concept: it says what
changes (how you get between workspaces) without saying which layout you use. b is c with the
horizontal setting removed later, if nobody wants it any more.

### D2. What is the switch, if there is one?

| Option | Pros | Cons |
|---|---|---|
| **a. `workspaces.axis = "horizontal" \| "vertical"`** | Names exactly what changes. The strip stays a layout in both settings. | Doesn't say "use this for the strip", so the docs have to make that connection. |
| **b. A "strip mode" (`mode = "strip"`)**: vertical workspaces, and every workspace a strip | One switch for one workflow, like niri. Simple to explain. | Ties two independent decisions together. `tall` and `grid` disappear in that mode, or come back as exceptions. Breaks C2 the other way round: navigation now decides the layout. |
| **c. Per display** (`displays.<n>.axis`) | A portrait display could use vertical and a laptop horizontal. | More config, and a window moved between displays changes axis. Can come later, on top of a. |
| **d. No switch, a or b of D1 hard-coded** | Nothing to choose. | See D1. |

**Decided: a**, global, with c possible later.

**Strip everywhere is left to daily use, and needs no mode.** Whether `tall` and `grid` are still
wanted on the vertical axis is decided by using it, not up front. A strip mode needs no setting
of its own anyway: `workspaces.axis = "vertical"` together with `layouts.default = "strip"` (and
`layouts.cycle = ["strip"]`, if wanted) gives it, from settings that already exist. If strip
everywhere turns out to be the only way the vertical axis is used, the docs can show it as a
ready-made combination of settings. That way, b's convenience is there without its cost to C2.

### D3. Can strip and non-strip workspaces be mixed?

This mostly depends on D1.

**With vertical workspaces**, mixing is natural. A `tall` workspace is a strip whose content fits
the view: a sideways swipe has nothing to scroll and does what a swipe does on a strip whose windows
all fit, which is nothing (or a rubber band, #32). C1 and C2 hold.

**With horizontal workspaces** the options are:

| Option | Pros | Cons |
|---|---|---|
| **a. As now**: on a strip, the swipe scrolls and never switches | Built and used. | Breaks C1 and C2. An empty strip workspace can't be left (#40). |
| **b. Spill over** (#40): the swipe scrolls the strip, and at its end goes on to the next workspace | One gesture for both. Nothing gets stuck. | The meaning of the swipe depends on where the view is (C1 weaker). Switching workspaces with a long strip takes several swipes. When does a scroll that reaches the end become a switch, and what about a flick? |
| **c. The strip only exists with vertical workspaces** (`layout set strip` says it needs `workspaces.axis = "vertical"`) | Removes the exception completely. | Takes away a feature that's used every day today (C6), unless vertical is good enough to replace it. |
| **d. A modifier**: the swipe switches workspaces, and the swipe with a modifier (or with four fingers) scrolls | C1 holds. | Hard to find. Four fingers clash with macOS's Spaces swipe. |

**Leaning:** mixing allowed with vertical workspaces. With horizontal ones, **a** for now and **c**
as the goal once the vertical axis has proven itself. **b** would be a second exception rather
than fewer exceptions.

### D4. What does a workspace switch look like on the vertical axis?

| Option | Pros | Cons |
|---|---|---|
| **a. The overlay slides pictures vertically. Without permission, the switch is instant.** | C3 with the permission. Instant is today's rule for displays with a neighbour, so the fallback isn't new. | Without permission, there's no motion at all. |
| **b. Without permission, a horizontal slide** | Some motion. | Lies about the geometry (C3). The swipe would go up while the windows move sideways. |
| **c. The vertical axis requires the permission** (the setting falls back to horizontal, with a notice, as `overview.pictures` falls back to outlines) | Clear. One rule: vertical means pictures. | Switches axis behind the user's back. |

**Decided: a.** Screen Recording is an acceptable requirement for a smooth vertical switch.
Without it, the vertical axis still works, but switches are instant, so c (forcing the axis back
to horizontal) isn't needed. This also changes a decision in `design.md`, "Considered and
dropped: a vertical slide". The windows still can't move vertically, but their pictures can.

### D5. Gestures

With vertical workspaces, the 3-finger swipe up and down switches workspaces, and the sideways swipe
scrolls the strip. Two questions follow:

**Where does the overview go?**

| Option | Pros | Cons |
|---|---|---|
| **a. Pinch** (or spread) | Unused by erwin. "Zoom out" fits the overview's camera. | Not measured: can the listen-only gesture tap read a pinch, and does macOS's Launchpad/desktop pinch interfere? |
| **b. Four fingers up and down** | Same direction as now. | `gestures.fingers = 4` and macOS's defaults use four fingers too. |
| **c. A swipe past the first or last workspace opens it** | No new gesture. | The row's swipe gives a little at the ends, while `workspace focus` goes round. Two different "ends" then. Easy to trigger by accident. |
| **d. Only a command or key** | Nothing to build. | Loses a gesture that exists today. |

**Decided: a (pinch) if it can be read, b (four fingers up and down) otherwise.** First comes a
measurement for `macos-behaviour.md`: does the listen-only gesture tap see a pinch (magnification
events), with how many fingers, and what do macOS's own pinches (Launchpad, show desktop) do at the
same time? If the answer is b, it clashes with `gestures.fingers = 4`. Then the overview takes the
other count of fingers (three), or only a key.

**Changed: a setting per action first, pinch deferred.** Rather than one gesture fixed for the
overview, `gestures.workspaces`, `scroll` and `overview` each name their swipes, with three or
four fingers and either direction (`design.md`, "Which swipe does what is a setting per action").
That gives the overview b on the vertical axis now (a sideways swipe only with `scroll` moved off it), and settles d (D3) as a
choice: `scroll = "swipe-3-vertical"` frees the sideways swipe for the workspaces. The pinch
measurement is still open; once it is done, a pinch would be one more value for the settings.

**What does a sideways swipe do on a workspace whose content fits?** Nothing or a rubber band, as
on a strip whose windows all fit (see D3). Moving the focus would be another meaning (C1).

On the horizontal axis, gestures stay as they are.

### D6. The overview

| Question | Options |
|---|---|
| Which axis are the cards on? | Follow `workspaces.axis` (C3): vertical means a column of cards per display, displays side by side. `wrap-at` then wraps into columns. Or keep rows regardless: simpler, but the zoom from a card back to the display then moves the wrong way. |
| What does a strip card show? | **The view**, as now: the card is the display. **The whole strip**, with the view marked: the overview is the one place where you can see what is out of view, which is what an overview is for. A strip card would then be wider than the others (or scaled to fit, and smaller). |
| Which swipe moves in the overview? | The same axis as outside it. On the vertical axis, a sideways swipe in the overview could scroll the strip card under the pointer. That's possible, but probably not needed at first. |

**Leaning:** cards follow the axis. Showing the whole strip is the more useful and more consistent
answer, but it can be a step of its own.

### D7. The menu bar

The text item (`1 [2] 3 4 ↔`) is a list in order, and the map is a line of thumbnails. In 22
points there is no room for a vertical map.

| Option | Pros | Cons |
|---|---|---|
| **a. The menu bar stays horizontal whatever the axis: an index, not a picture** | It fits. The order is right. | C3 doesn't hold here, so C3 has to be narrowed to "slides, swipes and the overview". |
| **b. In vertical mode, the map shows the current workspace's strip** (a minimap, as in niri's bar) instead of the workspaces | It shows what you can't see. | One item that means two different things depending on the setting. |
| **c. Each strip thumbnail shows the whole strip squeezed, with its view marked** | Consistent with D6's "whole strip". | At this size it can be unreadable. |

**Leaning: a**, and state openly that the menu bar is an index. Whether a strip thumbnail shows the
view or the whole strip should follow D6.

### D8. Commands

The commands are already free of direction, which keeps both axes consistent:

- `workspace focus next|prev|<n>` and `move-to-workspace` are about the order. Only the docs say
  "slides in from the right". They would say "the next one comes into view" instead.
- `window focus next|prev` is along the list, which in a strip is left to right. Focusing a window
  out of view scrolls the view, so the keyboard already has what the sideways swipe does.
- `window focus next --within display` goes on to the next workspace, which on the vertical axis
  is the one below. That's exactly niri's "focus down or the workspace below".
- `window shrink` and `grow` only apply to the strip, as `layout ratio` only applies to `tall`,
  and both refuse elsewhere.

**Is `erwin strip …` needed?** Probably not. Commands are grouped by what they act on (window,
workspace, layout, display), not by feature. A `strip` group would be the only exception, and in a
mixed setup it would act on a workspace that might not be a strip. The strip's own commands act
on windows (`window shrink`, `window grow`) or on the layout (`layout …`).

**Open:** do we want directional commands (`window focus left|right|up|down`, as yabai and
AeroSpace have)? They are the only thing for which the axis would show in the CLI. Without them,
the CLI is the same in both settings.

### D9. Where the axis lives in the architecture

The model doesn't change, so the axis isn't part of Tiling. It's a value given to whatever turns
the model into geometry and input into intent:

- **Motion**: `SlidePlan` knows the direction of the picture slide. Real windows still move as
  today (parking).
- **Sessions**: which `SwipeTarget` a swipe locked vertically or sideways gets (`.row` or `.view`)
  is a pure mapping from the axis, in one place.
- **Overview**: `OverviewScene` lays out rows or columns.
- **Indicators**: unchanged under D7a.
- **Config**: `workspaces.axis` converted to a domain value (say `WorkspaceAxis`), next to
  `ScrollDirection` in Tiling or in Displays.

That fits the architecture as it stands: no new port, no dependency pointing up. Only the overlay
(#25) needs a port of its own, and it needs one anyway.

### D10. Names (C4)

| Term | Problem | Candidates |
|---|---|---|
| "row of workspaces" (`WorkspaceRow`) | On the vertical axis, it's a column. | Keep **row** for the order and say "side by side or one above the other" for the geometry. Or use a neutral word ("the display's workspaces"). Avoid **stack** (`tall`, `vstack`) and **strip** (the layout). |
| "parked" for a strip window out of view | One word for two concepts. | Docs: "out of view" for the strip and "parked" for other workspaces. The code can keep the mechanism's name. |
| "strip" | Fine as a layout name. Niri calls it "scrollable tiling". | Keep it. |

## Combinations that hold together

| | Axis | Switch | Strip on horizontal axis | Consistency | Cost |
|---|---|---|---|---|---|
| **A. Status quo + spill over** | horizontal | none | spill over (D3b) | C1 and C2 partly broken. C5 and C6 hold. | Low |
| **B. Axis setting** | setting | `workspaces.axis` | today's exception, phased out | C1–C3 hold on the vertical axis. C5 is instant without permission. C6 holds. | Overlay + slide, swipe, overview variants |
| **C. Strip mode** | vertical in strip mode | `mode` | doesn't exist | Consistent within each mode, but C2 is turned around: navigation picks the layout. | Like B, plus a second set of rules |

**Decided: B.** It's the only one where the strip becomes "just a layout" again, and it does so
by fixing navigation, not by bending the strip. C's convenience comes from combining settings
(D2).

## Order

The axis comes first, the overlay goes on in parallel. Without the overlay, switches on the
vertical axis are instant (D4), which is the lasting behaviour without the permission, so nothing
built first is temporary. The decisions left to daily use (D2, D3) need the vertical axis in use
as early as possible. And the axis doesn't wait on the prototype (#274), whose questions (delay
before the first frame, the hand-over to real windows) are still open. The cost: until the overlay
lands, a vertical swipe can't follow the fingers. It switches once it passes the threshold.

1. **The axis, a thin slice** (built in #284, with the vertical slide through the overlay, which
   the merged picture slides made possible): `workspaces.axis`, turned into a domain value; the swipe mapping in
   one place (on the vertical axis, a swipe up or down switches workspaces instantly once it
   passes the threshold, and a sideways swipe scrolls the view); the overview swipe off on the
   vertical axis until 2 is in; the docs.
2. **Measure pinch** through the gesture tap (D5), alongside 1. Still open.
3. **The overview gesture**: built as a setting per action, without pinch (D5).
4. **The overview in columns** (D6), then strip cards showing the whole strip, and the menu bar's
   strip thumbnails with them (D7).
5. **The overlay** (#25) as a way to slide, its port taking a direction from the start: first
   horizontal, then vertical, then a vertical swipe following the fingers.
6. **Daily use.** Then remove the strip from horizontal workspaces (D3c), and decide whether strip
   everywhere becomes the documented vertical setup (D2).

## Decided in discussion

- **D3:** with horizontal workspaces, today's exception stays until the vertical axis has proven
  itself. Then the strip is only offered on the vertical axis (c).
- **D6:** overview cards follow the axis (#304). On the vertical axis a strip card shows the whole
  strip, its view marked by the card's border: the card stays the size of the others, and the
  strip reaches beside it out to the sides of the display, fading out there. A sideways swipe in
  the overview scrolls the bordered card's strip (#310). See design.md, "Overview".
- **D7:** the menu bar stays horizontal. It is an index of the workspaces, not a picture of where
  they are, so C3 covers slides, swipes and the overview. A strip thumbnail shows what the
  overview card shows.
- **D8:** no `erwin strip` group and no directional commands for now. The commands stay the same
  on both axes.
- **D10:** "row" stays the name of the order of a display's workspaces, on both axes. The docs say
  "out of view" for the strip's hidden windows and keep "parked" for other workspaces.

## Open questions

1. Should the strip's view scroll through the overlay too? That would make scrolling smooth and
   would also cure the windows leaving beside a left Dock (#34). The sliding over a neighbour
   (#35) no longer needs it: a window reaches at most a quarter past such an edge and jumps
   there (`design.md`); pictures would hide that jump.
2. A vertical swipe following the fingers through the overlay: the prototype covers slides started
   by a command, not a swipe. What is the delay before the first frame there?
