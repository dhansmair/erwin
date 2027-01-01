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
  puts back every window's place and frame, the view and the focus. There are two exceptions. A window that
  `[apps]` assigns to another workspace takes the focus there, and closing it stays there. And where
  another window moves into the closed one's place, that one gets the focus (Q15). In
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
  1. to a window on the same page, if one is left: the one after the closed window in the list, else
     the one before it;
  2. with the page gone, to the window last used on the page before it (with no page before, on the
     one after), as when a page is turned.

  Layouts without pages count as one page, so nothing changes there: the window after the closed one
  moves into its place, and the focus stays at that spot on screen. Considered instead: the window
  used just before, which makes the next focus depend on what one did and not on what one sees, and
  the one before in the list, which brings the focus back after a window opened briefly in the middle
  of the list. The price of today's rule is that there it goes to the window after. A window that
  opened a page of its own does lead back: in `A B/C`, `W`, `D` with A used before W, closing W goes
  to A and not to D.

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

- **C7.** The marks are for the places of windows. The focus doesn't come back in any layout
  when the window wasn't opened at the end of the list (decided, see "Decided for every
  model"). O2 moves no window that was there, so only the focus and the view have to go back. O3 has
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

A strip divided into pages, each exactly one display wide.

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
| State | none: the pages follow from the list and the widths | the breaks in the list, below |
| W closes | the later columns move back | its page goes away again |
| Weakness | windows change pages unasked (C8) | pages with few windows can build up |

**Decided: fixed pages (O10).**

### The model: a list with breaks

**Decided.** A workspace's windows are one ordered list, as in every layout. Between two neighbours
there is a **break**, one of three, from weak to strong:

| Break | Written | The next window is |
|---|---|---|
| row | `/` | below, in the same column |
| column | a space | beside, in a new column |
| page | `│` | on a new page |

So `A B/C │ D` says all there is to say about the arrangement on screen. It is stored as pages with
columns ("How it is stored"), which is the same thing with the breaks as edges; in erwin as the list and
the shape of its pages ("For the first version"). Two rules hold at all
times, here for two columns (Q33 has more):

- **A page has at most two columns.**
- **A page with two or more windows has two columns**, never one stack. So a page is two numbers: how
  many windows are on the left and how many on the right.

Everything else is what a command does to the breaks (`*` marks the window in use):

- **Open.** The second window on a page goes beside the first. After that a new one goes under the one
  in use, whichever column that is in: the first column is a column like any other. A column takes a
  set number of rows this way (**rows per column**, two to begin with). With one too many, a window
  goes over to the next column and so on, up to the nearest one with room: on the left if there is
  one, else on the right, else a new column in front. With three rows and three columns that gives
  `A`, `A B`, `A B/C`, `A B/C/D`, `A/B C/D/E`, `A/B/C D/E/F`, `A B/C/D E/F/G`. A page takes columns
  times rows, so four windows with two of each; then a new one gets a page of its own, right after.
- **Close** puts the page back as it was before the window opened, if nothing changed there since; that
  is what the round trip needs once opening moves other windows. Otherwise the others stay in their
  columns, if those are enough. If not, the nearest stack gives up a window and the page opens up:
  `A B/C` leaves two side by side, whichever closes. A window alone takes its page with it. A window
  that moves off a page leaves it this second way.
- **Grow** makes room on the page first. With windows below the one in use and a column beside, the
  bottom one goes into that column: the column break slides over it, `A/*B/C D/E` becoming
  `A/*B C/D/E`. Otherwise it strengthens the break after the column in use, and what is beside goes to
  another page. Where that is a page break or the end of the list, it strengthens the break before
  the column's last window: the bottom one is let out, or a lone one leaves the column beside it.
- **Shrink** weakens the break after the column in use, and what is next comes in: beside it a whole
  column, `*A │ B/C D` becoming `*A B/C │ D`, under it one window. The old break goes after what came
  in, so what follows stays apart. It only ever brings windows to the one in use: with nothing after
  the column in use, it does nothing. Going back to the page before is a move to the left. (It did both
  until moves went left and right.)
- **Move left and right** takes the window in use to the column on that side, from any row of its own.
  This is the move erwin gets.
  - It lands in the place nearest to the height it had: `A B/*C` to the left becomes `A/*C B`, `A *B/C`
    becomes `*B/A C`. One of full height goes to the middle. Of two places as near, it is the outer
    one, and the upper one for a window from the middle.
  - Alone in its column, where joining the other would leave one stack, it trades sides with that column:
    `*A B/C` to the right becomes `B/C *A`.
  - Past the page's edge it joins the page there, landing by height too, and leaves its own page as
    described under Close. With no page there it gets one: `A B/*C` to the right becomes `A B │ *C`. Out of a
    stack at the very left it gets a column first, `*B/A C` becoming `*B A/C`.
  - A page with a free column (with three allowed) gives the window that column first.
- **Move along the list** (`move next|prev`) takes the window in use past what is next to it. It isn't in
  the first version:
  - a window in its column: the two trade places, and the breaks stay.
  - the column's edge: it joins the column beside, `A *B/C` becoming `A/*B C`. Alone in its column it
    trades places instead, as it would leave one stack behind.
  - the page's edge: it joins the next page at the side it came over, `A B/*C │ D E` becoming
    `A B │ *C/D E`. Trading places there sent a window back the other way, which was confusing to
    watch. The rows per column don't limit it, as with shrink: they are for new windows.
  - the last place, where there is nothing to join: it makes a page, `A B/*C` becoming `A B │ *C`.
  - the first place: it makes a column, the big place on the left (`*B/A C` becomes `*B A/C`), and from
    there a page (`*B │ A C`). The two ends differ because only the first has a place to aim for; at
    the end, a column of its own would stack the windows before it. Alone on its page, it stays.

  So no other window ever changes page.
- **Swap** trades the window in use with its neighbour in the list, on the same page; the breaks stay.
  At the page's edge it goes straight onto the next page, alone: trading there sends the other window
  back to the page one leaves, which is confusing to watch. It makes no column on its own page first, as a move does. So no command moves another window to another page unasked but grow and
  shrink. The price is distance: past pages of one window, trading took one press each. It stops at
  the ends of the list, where there is nothing to trade with (decided): a new page or column is made by a move. In today's
  strip `window swap` should stop there too; in the layouts that show all windows at
  once it keeps going round, as the other end is in view there (decided).

A break is strengthened or weakened to the next value that keeps a page to two columns. Where grow or
shrink would leave the page in use as one stack, it goes on for one more step in the same direction;
a page left behind as one stack opens into two columns.

**Grow and shrink take each other's steps back, and so do moves both ways.** Both `A/*B C` and `A *B/C` grow to `A *B │ C`, so no
rule that looks at the arrangement alone can lead back to each. The workspace therefore remembers the
steps just taken in one direction, and the other command takes them back one at a time, in any mix:
grow, grow, shrink, grow, shrink, shrink ends where it began. Any other command ends that, moving the
focus included; from then on what is seen decides, by the rules above. Nothing else depends on it.

| | `grow` | `shrink` |
|---|---|---|
| `*A B` | `*A │ B` | nothing to bring over |
| `*A B/C` | `*A │ B C` | `*A/B C` |
| `A/B/*C D` | `A/B *C │ D` | nothing, as it would be one stack |
| `*A B │ C` | `*A │ B │ C` | `*A/B C` |
| `A *B/C/E │ D` | `A *B/C │ E │ D` | `A *B/C/E/D` |

### Sizes

**Decided: a column has a share of its page's width, and a window a share of its column's height.** All
are equal to begin with. Dragging a divider moves only what it lies between: the two sides keep what
they had together, as in every layout.

- **The round trip holds for sizes too**: a window that opens takes as much height as the one above it,
  or below it at the top of a column, and closing it gives that back.
- **Sizes belong to the places, not to the windows**: trading places leaves them, and closing A in `A B/C`
  leaves B at the width A had. With B closed in `A B`, the next window beside A starts at half again.
- **A size goes with its place.** After `grow` and `shrink`, `A B` at 70 to 30 comes back as that by
  taking the steps back; with other commands in between it is half and half.

### Why the page edge is soft

**A workspace is one list, and pages are only where it breaks.** Reduced to its plainest form (a layout
per page, a move that only takes a window to the next one) a page would be a small workspace, and a
group a row of them, as in the lanes that grow. That was considered and dropped, because it brings
back what makes workspaces a chore once they are crowded:

- One has to notice, decide and tidy up. Here a window too many opens on the next page by itself.
- One can only send a window away. `shrink` brings windows from the next page to where one is.
- Sending a window elsewhere feels like leaving. Here the edge is one more break to pass.

So a command shouldn't treat a page as a place of its own, and the special cases of grow, shrink and
move at the edge are what they are for. **Leaning:** those three are the core; swap and going through
the page's layouts are conveniences, kept while they are used.

### What follows from it

- **The round trip (C7) holds by construction**: opening adds the break that closing takes away. Focus
  follows its own rule ("Decided for every model").
- **What is stored is what is shown** (next section). Minimized windows leave the workspace, as today.
- **A window sent from elsewhere arrives like a new one** (Q12, Q14).
- **A floating window belongs to its page** (Q13), which has a list of them: it leaves and
  comes back with the page, takes no room on it, and can be the only window on it. Dialogs and other
  windows erwin never tiles belong to no page.
- **A page grown to one window takes new ones** beside it. Reserving it would need a mark the breaks
  can't hold, and closing the new window makes it full again.
- **Windows change pages only by a command** (C8). Pages with few windows can build up, such as
  `A │ D`; `shrink` on A brings D over, and there is no command that packs them all (Q16).

### How it is stored

This is the prototype. erwin has the list already and adds only the shape ("For the first version"); what
follows about the way back holds for both.

**Decided: pages with columns, and the way back beside them.** The breaks are how an arrangement is
written and thought about. Stored as such, with windows that float, are hidden or were sent away kept
in the list, they made the prototype brittle: one list said both what is on screen and where a window
goes when it is back. Every command acts on what is seen, but had to change breaks beside windows nobody
sees, and most bugs the checker found came from that.

- **A page** has columns of windows with their sizes, and the windows that float on it. A strip is pages
  of one column. No command meets a window that isn't there.
- **The way back** is kept apart, and only leaving and coming back look at it: for each window that
  opened or left, its page with it and without it. Leaving and coming back undo each other as long as
  the page didn't change meanwhile. If it did, a window leaves by the usual rule and comes like a new one,
  under the one in use. This one rule covers opening and closing, floating and tiling, and
  sending a window away and back; hiding and showing an app will need no other.
- **For a page that is gone**, because the window was alone on it, the window before it is kept too, to
  put the page back in its place.
- **Several windows that leave come back exactly if the last to leave is the first back.** So an app
  shown again brings its windows back in reverse. erwin's `Departures`, which keeps an order with
  placeholders, stays: it gives the place in the list, and the way back gives the page.
- A window comes back as it is now, floating or tiled. One that floats goes to the page in use.

In the prototype this took a quarter of the code out of the model, and the check takes a quarter
of the time. For windows on screen it did the same as the list with breaks.

### The prototype

`devtools/model-prototype.html` is this model in a browser, to try by hand; `devtools/model-check` runs
it through random sequences against the rules above and the round trips. They cover places,
focus and sizes, not windows that refuse a size or anything else macOS decides. Most of the rules here came from trying the
earlier ones there. Once the layout is built, its Swift tests take over: the sequences tried here
become scenario tests, and the prototype can go.

### Looking at pages

- **The view rests on a whole page**, so no window is cut or half in view. The columns fill the page.
- **Windows that don't fit side by side overlap** (decided). An app can refuse a width; its window then
  stays within the page and covers part of the one beside it, and nothing else moves. A window with a
  maximum width can leave its column partly empty.
- **A swipe turns one page and focuses the window last used there** (Q20). It stops at the first and
  last page (Q9). `window focus next|prev` goes on to the next page at a page's end; no
  command of its own turns a page (Q21).
- **On the horizontal axis** a sideways swipe turns pages and never leaves the workspace, while on
  `tall` it switches workspaces. That is the strip's exception (C1, C2), so the layout is meant for
  the vertical axis.
- **To or from another display** a window jumps, as with the strip: the carry is off for every layout
  that scrolls (`WorkspaceController+CarryAcross`).
- **Saved state:** the pages, the way back of windows away and the page in view are saved with the workspace, so they
  survive a restart and an unplugged display.

### Beside today's strip

**Decided:** `pages` is a layout of its own next to today's strip, and the two share what they can.
Today's strip is pages of at most one column, half the view wide or all of it. So both can have one
state, and most of the code.

| Shared | Differs |
|---|---|
| Pages with columns, in place of `ColumnID`; closing, `grow`, `shrink`, the way back | How many columns a page can have |
| The heights of rows, and learning windows' minimum and maximum widths | Widths: a share of the page; in the strip each column has its own |
| Mouse resize: the divider between two columns in view, and between rows | The outer edges of a page aren't dividers |
| The view that scrolls, parking, swipes, the overview's wide card (`ScrollingLayout`) | Where the view can rest |

That would change today's strip in small ways, such as what `grow` does first, so it is to be checked
against `strip-layout.md` before the two are merged. Switching from any
other layout, the windows fill pages in list order as if opened one after the other.

One thing in the code doesn't fit yet:

- `ScrollingLayout.insertionIndex` lets a layout say where in the list a new window goes, but not
  change its state. Here a new window comes with a break.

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

## For the first version

**Decided:**

- **erwin keeps its list, and the layout only the shape**: the number of windows in each column of each
  page, and the sizes. Opening, closing, `grow`, `shrink` and floating never change the order of the
  other windows, so the two together are the pages, and nothing is stored twice.
- **`focus` and `move` left and right work in every layout.** Elsewhere the focus goes to the nearest
  window on that side, and a move trades places with it.
- **Settings:** the rows per column (2) and the most columns (2, up to 3). A page has at least two columns
  if it has the windows (Q28), without a setting. The memory for the opposite command is always on.
- **`pages` is recommended with vertical workspaces**, not tied to them, and is left out of `layout next`
  while it is experimental.
- **A window whose page changed while it was away** goes to its place in the list, as in the other
  layouts, where the prototype puts it under the one in use.
- **Floating windows stay in view when a page turns**, as in the strip. That they belong to a page (Q13)
  comes later, if it is missed.

## Tried and dropped

So that nobody has to find out twice:

| Idea | Why not |
|---|---|
| The first column as a main column that new windows never enter | The other columns fill up beside it, and no window is more important than another |
| Two windows trading places over a page's edge | One goes the other way, which is confusing to watch |
| A move at the end of the page that stacks the windows before it | It changes windows that had no part in it |
| Left and right as a cycle through all four places of two windows | The way back should be the way there; the cycle is a command of its own (Q30) |
| A full window moving past whole pages with left and right | A step too many can't be taken back, and it never joins a page (Q32) |
| `shrink` sending the column in use to the page before when nothing follows | A second meaning for one command; a move to the left does it |
| `shrink` bringing windows from both sides at once | It did two things in one press |
| `grow` making the window full at once | It has to be the inverse of `shrink`, one window at a time |
| A command per page layout instead of `grow`, `shrink` and `move` | It makes each page a small workspace ("Why the page edge is soft") |
| Unseen windows kept in the list with their breaks | Nearly every bug came from it ("How it is stored") |
| Packing pages that have room, or windows changing pages by themselves | Nothing leaves unasked (C8) |
| Showing pictures of the windows instead of the windows, with input passed through | macOS has no reliable way to pass clicks to a window that is elsewhere, menus open at the real window, and the recording would run all the time |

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
are answered or fell away with the lanes. They are asked one at a time, and an answer moves to the part of this document it settles, marked **Decided**.

### The structure

- **Q2. Is a group a fixed place or a temporary collection?** **Leaning: both.** Fixed groups from the
  config, always there and always in the same place, and below them temporary ones that go away with
  their last window. The fixed ones keep their numbers whatever the temporary ones do, so C6 holds.
  Still open: how a temporary group starts (a command, or going past the last group), and whether it
  has a number, which numbers being unique across displays makes harder. It can come after the
  pages layout.
- **Q6. How often is C12 needed** in daily use?

### The pages layout

- **Q23. How many windows can a column hold?** Today's strip stops at 4. In the prototype new windows stack up to
  the rows per column, and commands as many as one likes. **Leaning: the same in erwin.**
- **Q28. May a page be one stack?** Ruled out so far, which costs three special cases: grow and shrink
  going a step further, pages opening into two columns by themselves, and a move trading places for a
  window alone in its column. With stacks allowed all three go, and a move uses the free column at both
  ends. A move off a page then leaves the others in their columns, where it otherwise closes up like
  a window that closes: `*A B/C` leaves `B/C`, not `B C`. In return a page of wide, low windows is one press away. **Decided: not by default**, as it adds a
  stop to most moves; `min-columns = 1` allows it.
- **Q29. Does a move off a page always go to a page of its own first?** **Decided: no**, only where no
  page follows. Tried as a switch: it made every move the same whatever pages are around, for a press
  more at each page, and was never missed.
- **Q30. A command that turns a page like a wheel?** Every window goes to the next place clockwise, up
  the left column and down the right one, whichever is in use: `*A B/C`, `C *A/B`, `B C/*A`, and round
  again. The places and their sizes stay, so it never changes the arrangement or another page. Two
  windows have four places where a page may be one stack: `*A B`, `*A/B`, `B *A`, `B/*A`. Without
  stacks they trade places. One stack goes round from top to bottom. Liked in the prototype,
  on space; not in the first version.
- **Q31. Does a move go along the list, or left and right?** Along the list it passes every window of a
  stack, down and then suddenly to the right. Left and right it goes to the next column or page from
  anywhere in the stack, `A/B/C *D` becoming `*D A/B/C` in two steps where a page may be one stack, in
  one where not. Up and down in a stack is then a swap. **Decided: both are commands of their own**, and
  no setting: whoever binds left and right to a key wants just that. Against left and right: the focus goes along the list, so the keys would mix two ways of thinking,
  and with three windows on a page a stack is short. For it: along the list, one key means down and
  then right. Going by direction has to cover the focus as well: it goes to the
  window last used in the column on that side, or in the nearest column of the page there.
  Left and right are no cycle, that is what Q30 is for: the way back is the way there, `*A B/C`,
  `B/*A/C`, `B/C *A` and back. The window lands in the place nearest to the height it had, the same
  from both sides: `A B/*C` becomes `A/*C B`, `A *B/C` becomes `*B/A C`, and one of full height goes to
  the middle. Of two as near it is the outer one, so the lowest window stays the lowest, and the upper
  one for a window from the middle. The same goes over a page's edge.
  Without the memory this undoes 61 to 70% of the moves in arrangements of up to five windows,
  depending on the other switches (53 to 62% before). What is left is mostly a window that gets a full
  column of its own, `*A/B C` to `*A B/C`, and a page that closes up behind it.
- **Q32. A command that moves a whole page?** The page in use trades places with the one on its left or
  right, with everything on it, and neither changes: `X │ A *B/C │ D E` becomes `X │ D E │ A *B/C`. The
  opposite one always undoes it. In the strip it would be the column. It covers distance, which move and
  swap no longer do. Tried first as what left and right do to a window alone on its page, and dropped:
  a step too many off a page then can't be taken back, and no full window joins a page any more. In the
  prototype on ctrl+alt+h and l; not in the first version.
- **Q33. How many columns does a page have?** The two rules, at most two columns and never one stack,
  are one: between MIN and MAX columns, as far as the page has windows. 2 and 2 are the rules above,
  MIN 1 allows one stack. With MAX 3 one principle covers the commands: a free column is used first. Moving
  gives `A *B/C`, `A *B C`, `*B/A C`; shrink fills the free column from the next page before a window
  goes under; grow sends the outer column away first, the last one before the first. Opening is the
  other way round, rows first, as a new column makes every window narrower. Closing them goes back the same way. Widths are
  ratios between neighbours, as heights are. The model has no upper limit; up to 5 are checked.
  Against more than two: another stop for each move and shrink, and narrow windows. **Decided:** two by
  default, up to three as a setting (`max-columns`). The minimum is a setting too (`min-columns`, 1 to 3,
  two by default).
- **Q24. When does a swipe count as having turned the page?** In the prototype the title follows from
  halfway, which feels faster than at the end. In erwin the menu bar could do that; for the focus it
  is riskier, as apps react to it.
