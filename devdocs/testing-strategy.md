# Testing strategy

erwin is tested in three layers, a pyramid: many fast unit tests, fewer scenario tests of the
whole server on fakes, and a small end-to-end suite on real windows that runs before every
release. This file says what each layer covers and where a new test goes.

## The layers

| Layer | Covers | Where | Run |
|---|---|---|---|
| Unit (`make test-unit`) | A pure decision (ErwinCore), one controller on a `Model` and `ControllerContext`, a plain server type (Animator, Debounce, WindowRegistry), the window system on fake Accessibility and workspace clients, config, wire format, CLI parsing | `Tests/<Target>Tests/`, mirroring the sources (`devtools/check-test-paths`) | every commit |
| Scenario (`make test-scenario`) | The whole server on fakes: displays, windows and workspaces given; an input (a command, a window event, a swipe, a drag, a display change); the lists, frames, focus and parking that come out, and the log lines (`logged`) | `Tests/ErwinScenarioTests/<Feature>/`, built on `Scenario` | every commit |
| End to end | Real erwind on real macOS: the AX layer, the event taps, timing, where macOS clamps a window, the menu bar | `devdocs/testing-catalogue.md`; `devtools/live-check` | before every release, and after changing anything that moves windows |

## Where a test goes

At the lowest layer where the bug could show.

- **Unit** for a single decision: where a layout puts its windows, where a swipe settles, what a
  controller returns for an input. Decisions in ErwinCore are tested without fakes.
- **Scenario** for a behaviour `docs/` promises, seen from outside the server (*with three
  windows in `tall`, dragging the main window onto the stack puts it there*), and for bugs in the
  plumbing between parts: an event that reached the wrong controller, an echo that wasn't
  filtered, effects run in the wrong order. A scenario sets up its context, gives one input and
  checks what comes out. It doesn't reach into a controller.
- **End to end** only for what macOS decides: whether an AX call does what it says, whether a tap
  sees an event, timing, clamping, the menu bar. If an end-to-end item checks only logic, it
  belongs in a scenario test.

A bug fix comes with a regression test at the layer the bug could have been caught at, usually
the lowest.

ErwinPlatform is unit tested too, apart from the macOS calls themselves. Logic there that isn't
a direct call to macOS (the order things happen in, what is kept and dropped, reading pixels or
an app's states) sits behind a dumb seam over the framework and has tests, as the window system
does over `AXClient` and `WorkspaceClient` and the overview's picture source over
`WindowCapturing`, and `WindowPicture` without one. Core Animation
layers need no window, so what a layer is set to show is unit tested too. What stays untested
is thin: the panels, the display link, the event monitors, the framework calls behind each
seam; the catalogue checks them.

Where erwind reads meaning from a sequence of an app's notifications, as the window system does
for native tabs, a unit test replays the sequence recorded on the real app (`live-check
ax-events --trace` prints it as a `TabTrace`) and settles it at every point it could be split at, since macOS doesn't promise which
notifications arrive together, with the app showing its state from before the burst up to any
of them (`MacWindowSystemTests+TabTraces.swift`). A new app or macOS version
that behaves differently adds a recording, not a hand-written sequence.

## Writing a scenario test

```swift
@Test func droppingTheMainWindowOnTheStackSwapsIt() async {
  let scenario = await Scenario(workspaces: [1: [1, 2, 3]], layout: .tall)
  await scenario.drag(1, by: CGVector(dx: 900, dy: 300))
  #expect(scenario.list(1) == [2, 1, 3])
  #expect(scenario.frame(of: 2) == scenario.rect(.leftHalf))
}
```

- **The context:** `Scenario(displays:workspaces:showing:layout:config:)`. erwind starts from it
  as after a restart, so the test doesn't replay commands to get there.
- **The input**, in the words of `docs/`: `command("workspace focus next")` (through the real CLI
  parser), `focus`, `drag`, `swipe`. Each runs until things are quiet: the events handled and the
  clock advanced until nothing waits on it. Add an input to `Scenario` when a test needs one.
- **What the user sees:** `list(_:)`, `frame(of:)`, `rect(_:display:)`, `isParked(_:)`, `shown`,
  `focused`, checked with plain `#expect`.
- A scenario goes through what erwind is given (a command, an event) and reads what it did. It
  doesn't call into the manager or a controller, so the inside can be restructured without
  touching it.

## Expected values

Write the expected result independently of the code under test. A frame is a literal rect, or
worked out in the test from the display (a `Region`, such as `.leftHalf`), never by calling the
layout being tested. The frames a layout should produce are listed in `site/content/docs/layouts.md`, so a test can follow them.

## Socket tests

The IPC tests talk over real Unix sockets, which have pitfalls of their own:

- Don't block in `read()` on Swift concurrency's cooperative pool. A task-group version of the
  concurrent-clients test failed most runs; plain threads pass. The cause is suspected, not
  verified.
- A test that writes more than the socket buffer (about 8 KB) on the same thread that later reads
  deadlocks.
- Socket paths must stay short (macOS allows about 104 bytes), so use `/tmp/erwin-<id>.sock`, not
  `$TMPDIR`.

## The end-to-end suite

`devdocs/testing-catalogue.md` lists what to run on real windows: a row per check, with an id, why
it needs real windows, the scenario test that covers its logic and whether it needs a person. The
whole catalogue is run before every release, as a regression suite, not ticked off once: something
that worked on an earlier build says nothing about this one. Each run is written to
`devdocs/test-runs/` (the format is in `testing-catalogue.md`). Keep the list short. Anything that
can be checked by a scenario test belongs there, and anything that can be checked by a script
(`devtools/live-check`, `erwin window list --json`, `erwin debug windows`) shouldn't wait for a
person.

**Automate as much as possible.** A test a person has to run is skipped when time is short and
judged differently each time, so every layer aims to run without one. A row on real windows is
automated (`devtools/e2e`: commands, AppleScript, posted keys and mouse events) unless macOS
gives no way to post the input or read the result back; a manual row is marked as such, and its
action says what the person does. When a way is found, the row becomes automated.

## Working notes for tests

- **Socket tests** have pitfalls of their own (blocking reads, the buffer, the path length): `devdocs/testing-strategy.md`.
- **Test at the lowest layer where the bug could show** (`devdocs/testing-strategy.md`): a unit test for one decision, a scenario test (`Scenario`) for a behaviour seen from outside the server, real windows only for what macOS decides.
- The raw Accessibility and `NSWorkspace` calls can't be unit tested (they need a live GUI and permission), so they sit behind `AXClient` and `WorkspaceClient`, dumb one-to-one seams: test the window system above them against `FakeAXClient` and `FakeWorkspaceClient` (`Tests/ErwinPlatformTests/WindowSystem/`), and what macOS itself does with the catalogue in `devdocs/testing-catalogue.md`.
- **Scenario tests start from a `Scenario`** (`Tests/ErwinScenarioTests/Scenario.swift`): a context, an input, what the user sees. A test that needs what a `Scenario` can't give (the permission loop that erwind's main runs, a state file from an older erwind, no pointer input) says why and builds the manager with `ManagerHarness`, as the server's unit tests that need a manager do (`Tests/ErwinTestSupport/`, with the fakes, `settle()` and the list and frame helpers; it is a plain target, so it can't import Testing, and its declarations are `package`). Don't copy setup into a suite. `settle()` must stay `@MainActor`: a nonisolated version yields off the main actor and never lets the manager's event pump run.
- **Check real windows with the `live-check` skill** (`devtools/live-check`): window stacking, the menu bar item, where macOS really puts a window, and a replay of the slide. Use it after changing anything that moves windows, and to run the rows of `devdocs/testing-catalogue.md`.
