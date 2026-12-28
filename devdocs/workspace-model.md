# Workspace model: one model for workspaces, both axes and the strip

> **Working document**, under discussion (#279). What is decided is marked **Decided**. The
> structure is chosen provisionally, until daily use confirms it (see Order). It lists what a model
> has to do, the models on the table, and how each does against each criterion. Once settled, the
> decisions move to `design.md` and `architecture.md`, and this file goes away.
>
> `strip-concept.md` holds the discussion before this one: how the strip fits in, which led to
> `workspaces.axis`. Its criteria C1 to C6 are kept here under the same numbers.

## The question

A display has one row of workspaces, lying either side by side or one above the other
(`workspaces.axis`). So one direction is always unused, or used only by the strip. Wanted is a
model that:

- uses both directions: one to change **what you're doing** (work, social, a project), the other
  to move between **the screens that belong to it**;
- has room for one more window without squeezing the ones there. In practice three windows on a
  display are fine and the fourth hurts;
- covers horizontal workspaces, vertical workspaces, the strip and the other layouts as cases of
  one thing, not as modes with exceptions.

Two words are used below for all models alike. A **group** is a set of windows used together. A
**screen** is what a display shows at one time.

## Criteria

C7 is a **rule**: a model that can't keep it is out. The others are weighed against
each other.

### Consistency

- **C1, one meaning per input.** A gesture or a command does the same thing on every workspace,
  whatever its layout.
- **C2, layouts are local, navigation is global.** A layout decides how windows lie inside a
  workspace, never how you get from one workspace to another.
- **C3, the picture matches the geometry.** Slides, swipes and the overview show things where the
  model says they are, and the overview can draw every configuration. (The menu bar is an index.)
- **C4, one name per concept**, and the words users know keep their meaning.

### Compatibility

- **C5, it degrades gracefully.** Without the Screen Recording permission erwin still works and
  makes sense. Windows can't leave through the top or bottom of a display, so without pictures a
  vertical switch is instant.
- **C6, it keeps what works.** Today's configs, key bindings and workspace numbers go on working,
  and the horizontal setup stays fully usable.

### What happens to windows

- **C7, the round trip (rule).** Opening a window and closing it again, with nothing in between,
  puts back every window's place and frame, the view and the focus. The exception is a window that
  `[apps]` assigns to another workspace: it takes the focus there, and closing it stays there. In
  the matrices `~` means the view or the focus would still have to be put back.
- **C8, nothing leaves unasked.** Opening or closing a window doesn't send another window to a
  different screen.
- **C9, a new window opens beside the one in use**, as it does today.

### What it lets you do

- **C10, groups.** One direction switches the group, and a group can have more than one screen.
- **C11, room for one more.** A window too many has somewhere to go within its group.
- **C12, neighbours together.** With half-width windows A B C D, B and C can be seen side by side,
  not only A B and C D.
- **C13, a layout per screen.** Two screens of one group can have different layouts.

### Fit

- **C14, several displays.** Each display has its own, numbers stay unique across displays, and
  unplugging a display and plugging it in again puts everything back.
- **C15, one set of commands and settings.** They mean the same in every configuration, and no
  combination of settings is invalid or without effect.
- **C16, a contained change.** How much of the model and the code has to change.

## Decided for every model

- **A group belongs to one display (Q1).** Switching the group on one display leaves the others as
  they are, as switching workspaces does today.

- **A number leads to a group, at the screen last used there (Q3).** Screens within a group need no
  numbers: a window is reached by moving the focus, by turning pages, or with macOS's app switcher,
  which brings the window's workspace and page into view.

  Numbers belong to workspaces, so this makes **a workspace the group**, as in M3 to M5, and in M0
  with the pages layout. It takes away most of what M1 is for: numbered workspaces within a group.
  A lane would have to carry the number instead, and `workspace focus 3` would change its meaning
  (C6).

- **One layout per workspace is enough (Q4).** In the pages layout, `shrink` and `grow` give a page
  the shapes that matter (one full window, two side by side, one beside a stack), so no page needs
  a layout of its own. That leaves out M3.

- **A sideways swipe never leaves the group (Q9, Q10).** At the first and last page it gives a little
  and springs back (as #32 asks for the strip); it doesn't go round or on to the next workspace.
  This answers #40 with no. It is about the swipe within a workspace: a swipe between workspaces and
  the commands go round at the ends as they do today.

- **Closing a window never moves the focus off its workspace or its display (Q15)**, in any layout.
  With the workspace's last window gone, the empty workspace stays and nothing has the focus.
  Otherwise the focus goes:
  1. to a window on the same page, if one is left: the one used just before if it is there, else the
     one before the closed window in the list, else the one after it;
  2. with the page gone, to the page before it, by the same order (with no page before, to the one
     after).

  Layouts without pages count as one page. Today the focus goes to the window after the closed one,
  so this changes every layout, and `focus.md` with it. It makes C7 hold for the focus too: in
  `A B/C`, `W`, `D` with A used before W, closing W leads back to A and not to D.

**Where this leads:** workspaces up and down are the groups, with numbers; the pages of the
workspace's layout lie sideways, without. That is M0 on the vertical axis with the pages layout:
no new level in the model. Lanes (M1) stay an option until daily use has shown they aren't missed
(see Order).

## Two separate choices

The ideas so far answer two different questions, so they are compared separately:

1. **The structure (M):** what lies in each direction, and which level has the number and the
   layout.
2. **The overflow (O):** what happens to a window too many.

Most structures work with several overflow rules. Two bring their own: M4 is built on O4, and M5
on O6.

## Structures

| | Up and down | Sideways | Has the number | Has the layout |
|---|---|---|---|---|
| **M0. Today** | workspaces, or nothing | workspaces, or the strip's view | workspace | workspace |
| **M1. Lanes, fixed** | lanes | the lane's workspaces | workspace | workspace |
| **M2. Lanes, growing** | lanes | the lane's workspaces | see below | workspace |
| **M3. Pages** | workspaces | the workspace's pages | workspace | page |
| **M4. Paged layouts** | workspaces | parts of the layout | workspace | workspace |
| **M5. Strip only** | workspaces | the strip's view | workspace | none to choose |

**M0. Today.** One row of workspaces per display, on the axis `workspaces.axis` names. The strip is
a layout whose content is wider than the display.

**M1. Lanes, fixed.** A display has lanes, one above the other. A lane is a row of workspaces side
by side, set in the config, and remembers which one is current. A workspace is what it is today;
a strip workspace is one wider than the display. A sideways swipe moves along the lane, through a
strip and on to the next workspace (#40). Today's two axes are special cases:

```
lane 1   [1 tall] [2 tall] [3 full]       horizontal axis = one lane of N workspaces
lane 2   [4 <---- strip ----> ] [5 grid]  vertical axis   = N lanes of one workspace
lane 3   [6 tall]                         niri            = N lanes of one strip each
```

**M2. Lanes, growing.** As M1, but workspaces appear in a lane when they are needed and go away
when empty. A number then belongs either to a position, which shifts, or to the lane.

**M3. Pages.** A workspace is a list of pages, each with its own windows and layout: what a
workspace is today becomes a page. Pages appear and go away as needed. Workspaces lie vertically,
because on the horizontal axis both would want the sideways swipe. The strip could stay as a
page's layout.

**M4. Paged layouts.** A layout can have a maximum number of windows. The workspace's list is cut
into parts of that size, and each part is laid out one display further to the right. The parts
follow from the list and hold no state. Workspaces lie vertically, as in M3.

**M5. Strip only.** As niri: workspaces vertically, each of them a strip. The other layouts go.

### Matrix

`+` meets it, `~` partly, `-` doesn't. **O** means the overflow rule decides (next section).

| | M0 Today | M1 Lanes, fixed | M2 Lanes, growing | M3 Pages | M4 Paged layouts | M5 Strip only | Chosen |
|---|:-:|:-:|:-:|:-:|:-:|:-:| :-: |
| **C1** one meaning per input | ~ | ~ | ~ | ~ | + | + | + |
| **C2** layouts are local | ~ | ~ | ~ | ~ | + | + | + |
| **C3** picture matches geometry | ~ | + | + | + | + | + | + |
| **C4** one name per concept | ~ | + | + | ~ | + | + | ~ |
| **C5** degrades gracefully | + | + | + | ~ | ~ | ~ | ~ |
| **C6** keeps what works | + | + | - | ~ | ~ | - | + |
| **C7** round trip (rule) | O | O | O | O | + | ~ | + |
| **C8** nothing leaves unasked | O | O | O | O | - | ~ | + |
| **C9** opens beside the one in use | O | O | O | O | ~ | + | ~ |
| **C10** groups | ~ | + | + | + | + | + | + |
| **C11** room for one more | ~ | ~ | + | + | + | + | + |
| **C12** neighbours together | ~ | ~ | ~ | ~ | ~ | + | ~ |
| **C13** a layout per screen | - | + | ~ | + | - | - | - |
| **C14** several displays | + | + | ~ | + | + | ~ | + |
| **C15** one set of commands and settings | ~ | + | ~ | ~ | ~ | + | ~ |
| **C16** a contained change | + | ~ | - | - | ~ | ~ | ~ |

**Chosen** is what the decisions below lead to: M0 on the vertical axis, with the pages layout (O10).
Its marks are for workspaces in that layout, with today's strip still there for C12. Its one `-`, a
layout per screen, was accepted (Q4).

### Why

- **C1, C2.** Wherever a strip has neighbours sideways (M0 on the horizontal axis, M1, M2, M3), a
  sideways swipe scrolls it first and leaves it at its end, so the layout has a say in how far the
  next screen is. "Move along the lane" makes that one movement, but not the same effect
  everywhere. In M1 to M3 it is `+` for a strip alone in its lane or workspace, and without the
  strip. In M4 and M5 nothing but the workspace's own content lies sideways.
- **C3.** Today a strip is drawn whole in the overview on the vertical axis only. In the others a
  line per lane or workspace, with the current screens under each other, is the model itself.
- **C4.** M0 says "row" for what is a column on the vertical axis. M1 and M2 add one word and leave
  the others alone. In M3 "workspace" goes from a screen to a group of them.
- **C5.** M0 is `+` on the horizontal axis; on the vertical one, as chosen, it is `~` like M3 to M5. M1
  and M2 slide real windows sideways, and only a switch between lanes is instant. In M3
  to M5 that is every switch between workspaces.
- **C6.** In M1 a config without lanes is one lane, and numbers are unique across lanes as they are
  across displays, so `workspace focus 3` stays clear. In M2 numbers come and go, and with them key
  bindings and `[apps] workspace = 3`. M3 and M4 keep the numbers but have no answer for
  horizontal workspaces. M5 drops both those and the other layouts.
- **C7 to C9 for M4 and M5.** They are those of O4 and O6 below.
- **C10.** In M0 a group is one workspace, or several with nothing that holds them together.
- **C11.** M0 has room only in a strip: the next workspace belongs to something else. In M1 there
  is room until the lane's workspaces are full.
- **C12.** Only a view that moves by less than a screen can do it, so in M0 to M4 only a strip.
- **C13.** In M2 a workspace that appears needs a layout from somewhere, and it is lost when the
  workspace goes.
- **C14.** An unplugged display's lanes can wait below those of display 1, whole. In M2 numbers of
  one display shift those of another. In M5 every workspace has windows reaching past the display's
  edge, with the exceptions beside a neighbouring display (`strip-layout.md`).
- **C15.** M0 has settings that do nothing on one axis (`overview.wrap-at`,
  `overview.column-length`). M1 needs one list (`workspaces = [[1, 2, 3], [4, 5]]`) and no axis. In M2
  there is nothing to list, so nothing to configure per workspace. In M3 every command has to say
  whether it means the page or the workspace. In M4 a maximum means nothing in `full` or `float`.
- **C16.** M1 puts a level above `WorkspaceRow`, which reaches the saved state, the config, the
  swipes, the slides and the overview, and leaves `Workspace` alone. M2 adds creating, removing and
  numbering. M3 splits `Workspace`. M4 reuses the strip's view and parking. M5 is mostly removal,
  plus the strip's open edge cases.

## Overflow rules

| | A window too many… |
|---|---|
| **O1. Squeeze** | joins the workspace's layout, as today |
| **O2. The new one goes on** | opens on the next workspace or page of the group with room; the others stay |
| **O3. The last one is pushed** | goes in beside the one in use; the last window moves to the next workspace or page, and comes back when there is room |
| **O4. Parts of the list** | goes in beside the one in use; the last window of each full part moves on to the next, and back when one closes |
| **O5. Stack** | shares the last slot, one of them showing at a time |
| **O6. The row grows** | adds a column; the view scrolls (the strip) |
| **O7. A view of N windows** | goes in the list; the layout shows N windows that follow each other, and focusing past them moves the view on by one |
| **O8. A fixed master** | goes in the stack, which scrolls; the master stays |
| **O9. Pages layout, filled** | goes in beside the one in use; the columns are cut into pages in list order, so later ones move on |
| **O10. Pages layout, fixed** | goes on the page in use if that has room, else on a new page right after it |

| | O1 | O2 | O3 | O4 | O5 | O6 | O7 | O8 | O9 | O10 |
|---|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| **C7** round trip (rule) | + | + | ~ | + | + | ~ | ~ | ~ | + | + |
| **C8** nothing leaves unasked | + | + | - | - | ~ | ~ | ~ | ~ | - | + |
| **C9** opens beside the one in use | + | - | ~ | ~ | ~ | + | + | + | ~ | ~ |
| **C11** room for one more | - | ~ | ~ | + | + | + | + | + | + | + |
| **C12** neighbours together | - | - | - | - | - | + | + | ~ | - | - |
| **C16** a contained change | + | ~ | ~ | ~ | ~ | + | ~ | ~ | ~ | ~ |

- **C7.** The marks are for the places of windows. The focus doesn't come back today in any layout
  when the window wasn't opened at the end of the list (see "Decided for every
  model" for what is to change). O2 moves no window that was there, so only the focus and the view have to go back. O3 has
  to remember where the pushed window came from, and it is unclear what that is worth once
  something else happened in between. In O6 to O8 the windows return by themselves and the view has
  to be put back; whether the strip does that today hasn't been checked.
- **C8.** O5 covers a window. O6 to O8 scroll one out of view, but it stays next to where it was.
- **C9.** In O3, O4 and O9 it fails when the window in use is the last one on a full screen: then the
  new one moves on. In O10 it fails when the screen has no room, but the new window is then on the
  very next screen.
- **C11.** O2 and O3 are `+` where screens appear as needed (M2, M3), `~` in M1, where the group can
  fill up. Then the window is squeezed in, as in O1.
- **C12.** In O8 only the windows of the stack.
- O4 doesn't suit M1 to M3: it keeps every part but the last full, so it would pull windows out of
  workspaces and pages arranged by hand.
- O7 to O10 are layouts, not structures. Like the strip, they could be added to any of M0 to M3.

**Left out:** making room by recency and a hidden pool windows are called back from. In both, a
window's place no longer follows from the list. Overflow onto another display, because displays
are kept apart.

## The pages layout (O9, O10)

**Decided:** the discrete strip is called `pages` (`layout set pages`), and its parts are **pages**.
M3 also has pages, but there they are a level of the model, each with a layout of its own.

A strip divided into pages, each exactly one display wide. The view only ever rests on a whole
page, so no window is cut at an edge or left half in view, unlike in today's strip. The columns
of a page always fill it: a column between two halves that takes the full width has a page to
itself, and leaves no gap.

**Decided: windows that don't fit side by side overlap.** An app can refuse a width. Its window then
stays within the page and covers part of the one beside it; nothing moves to another page and no
column changes. A window with a maximum width can leave its column partly empty.

### In each structure

| | With the pages layout |
|---|---|
| **M0 Today** | No cut windows, and each sideways swipe is one screen. A workspace is the group (Q3). |
| **M1 Lanes, fixed** | C1, C2 and C11 become `+`: each swipe moves one screen, whether the next one is in the strip or the next workspace, and the strip grows while the numbers stay. Q9 would then mean that a swipe never leaves the lane. |
| **M2 Lanes, growing** | Mostly redundant: two things in the lane grow. |
| **M3 Pages** | Redundant: both have pages. |
| **M4 Paged layouts** | The same idea for one layout. O9 is O4 with columns. |
| **M5 Strip only** | The simplest strip, but without C12, the main reason to have only strips. |

The cost is C12 everywhere: B and C on two screens are never seen together. Keeping today's strip
as a second layout gives that back, along with its exceptions (C1, C2) wherever it is used.

### How the windows are divided

To keep the example short, two windows fill a page here. A is in use, and W opens:

| | O9, filled | O10, fixed pages |
|---|---|---|
| `A B / C D` becomes | `A W / B C / D` | `A B / W / C D` |
| State | none: the pages follow from the list and the widths | which page each column is on |
| W closes | the later columns move back | its page goes away again |
| Weakness | windows change pages unasked (C8) | pages with few windows can build up |

**Decided: fixed pages (O10)**, as follows from where new windows open, below.

### Where a new window opens

**Decided.** A page takes new windows until it has two columns, the second of them with two
windows. The next window opens on a page of its own, right after, and fills it.

| Windows | Pages |
|---|---|
| 1 | `A` |
| 2 | `A B` |
| 3 | `A B/C` (C under B) |
| 4 | `A B/C`, `D` |
| 5, with D in use | `A B/C`, `D E` |

So three windows look as they do in `tall`, and the fourth no longer squeezes them. In
full, a new window goes in after the one in use where it can:

- on a page with one column, it becomes the second;
- on a page with room in the second column, it goes in after the one in use, or at the top if the one
  in use is in the first column (with A in use in `A B`, W gives `A W/B`, as in `tall`);
- on a page without room, it opens on a new page right after, whatever was in use on this one.

For the windows' places, the round trip (C7) holds with nothing remembered (the focus has its own rule, above): a new second column halves the first and gives
the width back when it goes, a new window in the second column splits its height with the one
there, and a new page goes away with its last window.

**Decided: a page grown to one full window takes no new ones.** With A grown to full, W opens on a
new page right after. The page remembers it, not the window: it ends when another window joins the
page or the grown one leaves it, and is saved with the page. Only the page of the window that grew
is kept, so with A grown in `A B`, B's page has room. A page with one window because nothing else is
there, or because the others left, has room too.

The limit is for windows that open. By hand a page can take other shapes, such as two windows in
the first column.

### `window shrink` and `window grow`

**Decided:** they work much as in today's strip. The steps in detail are a proposal, with one
difference that follows from pages always being full: a column can't be half wide with nothing
beside it.

| The column in use | `shrink` | `grow` |
|---|---|---|
| alone on its page, 1 window | the next column comes onto the page as the second, with all its windows. On the last page nothing moves (**decided**), and `erwin` says so | refused: already full |
| alone on its page, several windows | as above | lets the bottom window out, as the second column |
| beside another, 1 window | pulls in the next column's top window, from this page or the next; refused if there is none | fills a page of its own; the other column fills another |
| beside another, several windows | the same, up to 4 windows in the column | lets the bottom window out, onto a new page right after |

`shrink` on a window grown from the first column undoes it: `A B/C` with A grown is `A`, `B/C`, and
shrinking A gives `A B/C` again. For one grown from the second column it doesn't, as `shrink` always
takes from what comes next: with B grown in `A B`, it is `shrink` on A that brings B back.

### Windows sent away, hidden and coming back

**Decided (Q12, Q14): a window sent from elsewhere arrives like a new one.** It goes in after the
window last focused in that workspace, on that window's page if there is room, else on a new page
right after it.

**A window that comes back takes the place it left**: its page, its column and its row, even if the
page then holds more than its limit. With two other columns there by then, it joins the nearer one.
That is for windows that were hidden, floated, or sent to another workspace and back. So the
workspace remembers a place for each window away; a page or column gone meanwhile comes back with
it. Minimized windows come back as new ones, as today. Today's `Departures` remembers the place in
the list only, so it has to learn about pages.

### Tidying up

**Decided (Q16): no command that packs the pages together.** After closing windows, a workspace can
have more pages than its windows need, such as `A`, `D` where `A D` would fit. `shrink` on A brings D
over. A command can be added if that turns out to be needed often.

### Floating windows

**Decided (Q13): a floating window belongs to its page.** It leaves with the page when that turns and
is there again when it comes back, where it was. What follows:

- A page goes away with its last window, floating ones included, so a page can hold only a floating
  window.
- A page is therefore more than its columns, with an identity of its own. A new window opened while a
  floating window has the focus opens on that window's page.
- A floating window takes no room: the page's limit counts tiled windows only.
- Dragging a floating window doesn't change its page; the page it is on is the one in view.
- Today a workspace's floating windows don't scroll with the strip's view. Turning a page has to
  park them and bring them back, as switching workspaces does.

Dialogs and other windows erwin never tiles belong to no workspace, so to no page either.

### Moving windows and turning pages

- **`window swap`** trades places, across pages too, as in every layout, and the view follows the
  window in use. A drag onto another slot of the page in view does the same.
- **`window focus next|prev`** goes on to the next page at a page's end, and round at the
  workspace's.
- **Saved state:** pages, their columns and the page in view are saved with the workspace, so they
  survive a restart, and an unplugged display's workspaces keep them.
- **On the horizontal axis** a sideways swipe turns pages and never leaves the workspace, while on
  `tall` it switches workspaces. That is the strip's exception (C1, C2), so the layout is meant for
  the vertical axis.
- **To or from another display** a window jumps, as with the strip: the carry is off for every
  layout that scrolls (`WorkspaceController+CarryAcross`).

### Beside today's strip

**Decided:** the pages layout is a layout of its own next to today's, and the two share what
they can.

| Shared | Differs |
|---|---|
| Columns as runs of the list (`ColumnID`), with their widths and the heights of their rows (`StripLayoutState`) | Which columns make up a page: only the pages layout has pages |
| Learning windows' minimum and maximum widths | Widths on a page add up to the whole view, and a limit makes windows overlap instead of widening the column |
| Mouse resize: the divider between two columns in view, and between rows | The outer edges of a page aren't dividers, as in `tall` |
| A view that scrolls, parking, swipes and the overview's wide card (`ScrollingLayout`) | Where the view can rest: at pages only |
| `shrink` and `grow` as commands, and most of their steps | The steps that would leave a gap |
| | Where a new window goes |

Two things in the code don't fit yet:

- `ScrollingLayout.insertionIndex` lets a layout say where in the list a new window goes, but not
  change its state. Here a new window joins a column or starts a page, so the layout has to be
  able to do that when one arrives.
- `window shrink` and `grow` ask for the layout by name (`LayoutController`). They should ask
  whether the layout can do it.

Switching between the two keeps the columns. Coming from today's strip, columns are put on pages
from left to right, two to a page, and one wider than half on a page of its own. Coming from another
layout, the windows fill pages in list order as if opened one after the other. The widths on pages
are kept apart from the strip's, so going back finds those as they were.

## What the matrices show

- **M1 is the only structure besides M0 without a `-`, apart from what the overflow decides, and
  M0 has one**, on layouts per screen. M1's weak points are today's strip among neighbours (C1, C2), a
  lane that can fill up (C11) and neighbours on two workspaces (C12).
- **The chosen combination has the shape of M4**: workspaces vertically, parts of the layout sideways.
  It differs in the overflow, O10 for O4, so no window changes pages unasked (C8).
- **M4 is the strongest rival.** It is cleaner in use (C1, C2) and never runs out of room, but
  windows change screens by themselves (C8) and a group has one layout (C13).
- **M1 and M3 have the same shape.** They differ in which level keeps today's meaning of
  "workspace", which is what C4, C6, C15 and C16 pick up.
- **No overflow rule meets everything.** Of those with room for one more, only O2 and O10 send no
  window away (C8). O2 pays by never opening a window beside the one in use (C9), O10 by never
  showing two screens' neighbours together (C12), which O2 doesn't either.
- **M1 with O10 removes two of M1's weak points**, the strip among neighbours (C1, C2) and the lane
  that fills up (C11). C12 stays.
- **C12 needs a view that scrolls**, whatever the structure. If it matters often, the strip or O7
  stays in the picture.

The marks aren't weighted, so counting them decides nothing.

## Order

**Decided: the pages layout first, the structure after.** The layout fits M0 as it is and would be
needed in M1 too, so it is no loss if the structure changes. M0 is the provisional choice. Whether lanes (M1) are needed is
decided by daily use, with `workspaces.axis = "vertical"`: up and down switches the group, sideways
turns the pages of its one workspace.

Signs that lanes are missing:

- two parts of one group want different layouts after all, such as `tall` beside `full` (C13);
- a fixed place within a group is wanted, with a number to jump to or to send an app to, rather than
  a page that moves as others come and go;
- workspaces are used in pairs or runs that belong together, with the others in between in the way.

Signs that pages are enough: a group rarely has more than two or three pages, and the page wanted is
found without looking for it. How often B and C on two pages are wanted together (C12) says whether
today's strip stays useful, not whether lanes are needed.

## Open questions

Coming back to a group shows the page last used there, which Q3 settled. The numbers missing below
are answered or fell away with the lanes. They are asked one at a
time, and an answer moves to the part of this document it settles, marked **Decided**.

### The structure

- **Q2. Is a group a fixed place or a temporary collection?** **Leaning: both.** Fixed groups from the
  config, always there and always in the same place, and below them temporary ones that go away with
  their last window. The fixed ones keep their numbers whatever the temporary ones do, so C6 holds.
  Still open: how a temporary group starts (a command, or going past the last group), and whether it
  has a number, which numbers being unique across displays makes harder. It can come after the
  pages layout.
- **Q6. How often is C12 needed** in daily use?

### The pages layout

- **Q19. What happens to `A B/C` when A closes?** `B/C` stacked over the full width, by the rules as
  they are, or `B C` side by side, as `tall` would show them?
- **Q20. Which window gets the focus when a swipe turns the page?** Today's strip takes the first of
  the nearest column.
- **Q21. A command to turn the page?** Without one the keyboard goes window by window.
- **Q17. More than two columns on a page?** No step of `shrink`, `grow` or a new window makes a
  third, so **leaning: no**, until it is missed.
- **Q18. The word "page" elsewhere:** the docs explain workspaces as "side by side like pages". That
  has to go once a page is something else.
