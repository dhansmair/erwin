# erwin

A personal window manager for macOS, written in Swift. It replaces AeroSpace and Amethyst for one specific workflow:

- **xmonad-style tiling.** Each workspace is an ordered *list* of windows with a clear prev/next and a master (the first window). Typical use is two windows side by side, or one on the left and two stacked on the right. New layouts must be easy to add.
- **Workspaces side by side in a row**, like pages. You move left and right between them, and the view snaps to one. Each physical display has its own row.
- **Server plus CLI.** `erwind` runs in the background and owns all window state. `erwin` is a small client that sends one command and prints the reply. Hotkeys are not built in: bind keys to `erwin` commands with skhd, Karabiner or Raycast.

Windows are controlled through the macOS Accessibility API (no SIP changes). Workspaces work by parking the windows of inactive workspaces just past an edge of their display that touches no other display (the right edge, or the left one if a display lies to the right), and switching slides horizontally: macOS won't let a window leave through the top or bottom of the screen (measured; see `Parking` and `devdocs/macos-behaviour.md`). Nothing slides onto another display: on a display with a neighbour beside it, switches are instant. The one exception is a window sent to another display's workspace, which is carried across, crossing the border in one jump (`devdocs/design.md`).

**Terms:** a *display* is a physical screen; a *workspace* is one page of a display's row of workspaces. Don't use "monitor" for a screen, in code or docs (AppKit's event monitor API keeps its name). `site/content/docs/concepts.md` defines the user-facing terms.

Where things are written down (read the one that matches your change before you start):
- `devdocs/architecture.md`: the layers, ErwinCore's bounded contexts, the dependency rules. Read before adding a type, a folder or a dependency between parts.
- `devdocs/design.md`: design decisions and why; add one when it is made. `devdocs/macos-behaviour.md`: what macOS was measured to do; record new measurements there. `devdocs/macos-vm.md`: the macOS VM.
- `devdocs/testing-strategy.md`: the test layers and where a test goes; `devdocs/testing-catalogue.md`: the end-to-end catalogue run before each release (`devdocs/test-runs/`).
- `devdocs/focus.md`: what focus should do and why; read before changing how erwin reacts to a focus. `devdocs/delays-and-heuristics.md`: every timer and rule of thumb; update when one changes.
- `devdocs/workflow.md`: the full PR workflow, parallel agents, tooling notes (pre-commit, CI, SwiftLint, running by hand). `devdocs/REFACTORING.md`: the refactoring backlog. `devdocs/strip-layout.md`: the experimental strip layout; `devdocs/strip-concept.md`: how it fits erwin (the workspace axis), decisions under discussion. `devdocs/workspace-model.md`: criteria and models for lanes, pages and overflow, compared; nothing decided yet. `CHANGELOG.md`: what each release changed.
- GitHub issues are the only list of bugs, limitations and what isn't built (labels `bug`, `limitation`, `enhancement`, `question`, `unchecked`, `strip`). A new one gets an issue; a fixing commit says `Fixes #<n>`. A limit that will stay goes in `site/content/docs/limitations.md`.
- `site/content/docs/`: the user documentation (features, installation, getting-started, layouts, configuration, keybindings, commands, concepts, troubleshooting, limitations). Keep it in step when behaviour, settings or commands change; `docs/erwin.toml` is the sample config built into erwind. Users meet one erwin: say `erwind` only where the two programs must be told apart. Links between pages are relative (`commands.md#status`); links from the README use the full URL (`https://dhansmair.github.io/erwin/docs/<page>/`).
- `plans/`: git-ignored plans for work still to do; delete a plan once done and put its lasting decisions in `devdocs/design.md`.

## Layout

The file tree is the index: one type per file, a folder per feature (see Design principles), so `ls` shows what there is. `devdocs/architecture.md` has the layers, ErwinCore's bounded contexts and which way their dependencies point.

- `Sources/ErwinCore/`: the domain, pure, a folder per bounded context (a layout and its state in `Layouts/<Name>/`). It doesn't depend on ErwinRuntime.
- `Sources/ErwinRuntime/`: erwin as a running program: the log, the paths (socket, log, state, config), the version.
- `Sources/ErwinConfig/`: the config file, parsed into the domain's values; `docs/erwin.toml` is built in through the symlink in `Sample/`.
- `Sources/ErwinProtocol/`: what erwind and its clients agree on: the wire format, and what a menu bar item is given.
- `Sources/ErwinServer/`: the `@MainActor` `WindowManager`, a controller per feature in its own folder, and in `Ports/` the protocols in front of macOS.
- `Sources/ErwinPlatform/`: the only code that talks to macOS, a folder per port with its `Mac<Port>`. Only what sits above the dumb seams (`AXClient`, `WorkspaceClient`, `WindowCapturing`) and its pure pieces are unit tested; keep the rest thin.
- `Sources/ErwinIndicators/`: the menu bar items: pure models, unit tested, and thin AppKit classes.
- `Sources/ErwinClient/`: argv parsing, response formatting, the IPC client. `Sources/erwind/`, `Sources/erwin/`: the two executables.
- `Tests/`: a target per library, mirroring its sources; `ErwinScenarioTests` (a folder per server feature) and `ErwinTestSupport` (the fakes, `ManagerHarness`).
- `devtools/`: the developer scripts, each saying what it does at its top (`live-check`, `erwin-use`, `worktree`, `vm-setup`, `install-swiftlint`, and the writers of the site's animations).
- `site/`: the Hugo site (`hugo server --source site`), published by `.github/workflows/pages.yml`. Its theme is a git submodule: `git submodule update --init` before working on the site, or Hugo builds it without the docs and says nothing. The animations are written by `devtools/site-keyframes`, `layout-demos` and `feature-demos`: change their step tables, not what they write.

Keep the executables thin. Logic goes in the libraries, and anything that touches macOS (AX, NSScreen, timers) goes behind a protocol so tests can use fakes.

## Commands

```bash
make build     # swift build
make test      # swift test with the flags below; use this, not plain `swift test`. Quiet like `check`: VERBOSE=1 for everything
make test-unit / make test-scenario   # one layer of tests (devdocs/testing-strategy.md)
make test-scenario FILTER=WorkspaceSwitch   # only the tests whose name matches; works with all three
make install   # release build, copied to ~/.local/bin (site/content/docs/installation.md)
make format    # swift format over the whole tree, in place
make lint      # swift format lint and swiftlint (with TOOLCHAIN_DIR set) over the whole tree
make check     # lint and test, quiet (a line per step, the failing lines on error; VERBOSE=1 for everything)
devtools/erwin-use [brew|local|main|<folder>]   # which install `erwin` is, and restart erwind from it
```

- Running the pieces by hand, `erwind` tiling on permission, pre-commit, CI, SwiftLint install and the `timeout` workaround: `devdocs/workflow.md` ("Tooling notes").
- **Use `make test`.** The Makefile adds the flags the Command Line Tools need for Swift Testing and its macro plugin; `plugin for module 'TestingMacros' not found` means they were missing. A Claude Code hook (`.claude/hooks/guard-swift-test.sh`) refuses a bare `swift test`; for a few tests, pass `FILTER`.
- **Accessibility permission** goes to `Erwin.app`, or to the terminal that runs a bare `erwind`; which build runs which is in `site/content/docs/installation.md` and `commands.md` (start, stop, restart). **Never suggest switching off or removing that grant while `erwind` runs**: macOS can then stop all input until a forced restart (`devdocs/macos-behaviour.md`, "Events and taps"). Say `erwin stop` first.
- **Use `main`, not `master`, in Swift identifiers.** SwiftLint's `inclusive_language` rule rejects `master`. The CLI and wire format still say `master` (`ListTarget.main = "master"`).
- **swift-format owns layout.** Where SwiftLint rejects what the formatter produces, turn that check off in `.swiftlint.yml`; don't write the code around it. SwiftLint keeps what a formatter can't check. Its complexity limit (10) and 5-parameter limit apply: group parameters into a struct rather than splitting logic arbitrarily. A Claude Code hook (`.claude/hooks/format-and-lint-swift.sh`) formats each Swift file after an edit and lints it as the pre-commit hook will, so a file or type grown past the length limits shows at the edit, while the change is still small to move.

## Design principles

These guide every change: modularity, abstraction, grouping what belongs together, separation of concerns, with code sliced by feature. When a change would break one, restructure instead, or say why not. `devdocs/architecture.md` shows the structure they add up to.

**Every change fits the architecture, fixes included.** Before writing one, check where it goes in `devdocs/architecture.md`. If it doesn't fit as the architecture stands (it needs a new port, layer or bounded context, a dependency that points up, a decision outside its controller, or a change to the architecture itself), stop and discuss how to implement it with the maintainer first. A quick fix that doesn't fit is the start of strapped-on code.

- **Input, intent, update, effects.** Every input (a request, a window event, a gesture, a display change) is turned into an intent in domain words; one controller per feature handles it, updates the model and returns effects; the shell carries them out. A controller decides, it doesn't move windows.
- **Desired state, reconciled.** The model is projected to the frame each window should have, and only what differs from what macOS reports is moved. Echoes of erwind's own moves are filtered where inputs are interpreted, in one place.

- **Slice by feature.** Code that changes together lives together: a feature's types, its state and its tests sit in one folder (as `Sources/ErwinCore/Layouts/Tall/` and its tests do), not spread by kind (all models here, all handlers there).
- **One type per file, named after it**, so the file tree is an index of the types: `DisplayTarget` is in `DisplayTarget.swift`, a feature's extension of it in `DisplayTarget+Feature.swift`. The folder groups a family of types. A private helper type is nested in the type that uses it. Its tests are `DisplayTargetTests.swift` (or `DisplayTargetTests+Aspect.swift`) at the mirrored path in `Tests/`, the suite named after the file (`DisplayTargetAspectTests`); scenario tests, which drive `WindowManager`, are in ErwinScenarioTests instead, named after the behaviour and in the folder of their feature (`Displays/MoveToDisplayScenarios.swift`). SwiftLint (`file_name`, `one_declaration_per_file`) and `devtools/check-test-paths` check this.
- **Every piece of state has one owner.** Mutable state is `private` to the type that owns it. Others change it through that type's methods, which say what they do (`slide(to:)`), never through its fields. "Internal so the extensions can reach it" is a sign the state needs an owner.
- **Separate deciding from doing.** Decisions are pure values in ErwinCore (`SlidePlan`, `ScrollPlan`, `Snap`, `PointerCheck`), unit tested without fakes; the server carries them out. One place in the server moves and focuses windows; only ErwinPlatform talks to macOS.
- **Dependencies point one way.** `WindowManager` composes the parts and connects them. A part never holds a reference back to `WindowManager` or to a part above it: it is handed the shared model it needs (`inout` to change it) and returns what happened. In ErwinCore, a context imports only the contexts below it (windows and displays, then Tiling, then Placement, Motion and the rest; see `devdocs/architecture.md`); an import that would point up means a type is in the wrong place. SwiftLint's custom rules in `.swiftlint.yml` reject the common cases.
- **A new feature is a new type, not another `extension WindowManager`.** It is a controller in its own folder, with its decisions in ErwinCore. What stays `extension WindowManager` is the feature's input handling and pacing, never a decision.
- **One name per concept, the one users see.** Code uses the words of the user documentation, `site/content/docs/` (a display is a display, not a monitor). Rename when the two drift apart.
- **Name a type after its responsibility, not its technology.** Only the lowest layer, whose responsibility is a technology, is named after it (`AXBridge`, `AXClient`). A port's real implementation is `Mac<Port>`, its fake `Fake<Port>`; the ports live in `ErwinServer/Ports/`, and ErwinPlatform has a folder per port.
- **Layouts share their mechanisms.** What works in one layout works in all of them through the same code: a layout's own behaviour (the strip's view, its parked windows) extends the shared mechanism (the retile, the resize, the carry) instead of running beside it. A `scrolls` check or a per-layout branch that turns a feature off is a gap to close, not a design; when fixing one, look for the general mechanism first.
- **Abstractions earn their place.** A protocol needs two real implementations or a test seam. Prefer concrete `final class`es and structs, and keep the hot paths (each frame of a slide or swipe, each pointer move) free of existentials and allocation.

## Coding guidelines

@devdocs/coding-guidelines.md

## Testing notes

Test at the lowest layer where the bug could show: a unit test for one decision, a scenario test (`Scenario`) for a behaviour seen from outside the server, real windows only for what macOS decides. Read `devdocs/testing-strategy.md` before writing a test (scenario setup, `ManagerHarness`, socket-test pitfalls, `settle()` must stay `@MainActor`). Check real windows with the `live-check` skill after changing anything that moves windows.

## Working mode

- **Work in small increments, as commits.** One self-contained change at a time (a fix, one slice of a feature, a doc update), each building, tested and documented on its own, each its own commit; the pre-commit hook runs the deterministic checks on every one. **A pull request is the unit of review**, and the `code-review` skill is expensive, so a feature's increments go into one PR, not one each (see Pull requests).
- **Refactor behind tests.** Before a refactoring, add tests for any behaviour it touches that the tests don't clearly cover, in a commit of their own, so the refactoring commit changes no test (only setup). Check that each new test can fail: break the guarded code on purpose, see the test fail, and put the code back. `devdocs/REFACTORING.md` is the backlog.
- **Review a feature once it works.** When the last increment of a feature (or a fix that took several) is in, re-read everything its branch changed (`git diff main...HEAD`) against the design principles below: a decision that ended up in the server instead of ErwinCore, the same code written twice, state without one owner, names that no longer fit what a type does, comments the code already says. Do the small finds right away, each as its own refactoring commit behind the tests, and put larger ones in `devdocs/REFACTORING.md`. The feature isn't done until this pass is. Features built one increment at a time drift: each step looks fine alone, and only the whole diff shows what to tidy.
- **One commit per increment**, made as soon as it is done and the checks pass, with a message that says what changed and why. Don't bundle unrelated changes. If the working tree already holds other changes (the user's, or an earlier increment's), keep them out of the commit.
- **Every change reaches `main` through a pull request** (see Pull requests); `main` takes no direct pushes. The maintainer reviews and merges code. **A pull request that changes documentation only** (Markdown in `site/content/`, `devdocs/`, `CLAUDE.md`, the README, the changelog; no code, tests, config or tools, and `docs/erwin.toml` counts as code: erwind builds it in) the agent merges itself, without waiting for a review.
- **The pre-commit hook stashes unstaged changes but not untracked files**, so it compiles new files that belong to a later commit. When committing part of the tree, set those aside first with `git stash push -u -- <paths>`.

- **Nothing about anyone's personal setup.** The repository is public. Code, comments, tests, docs, plans and commit messages describe a setup in general terms ("an external display above the built-in one", "the Dock on the left"), never the developer's own: no display models, no machine paths or account names, no tools only one person runs. Never write down what was on screen: window and tab titles, document names, page contents, the windows someone had open (log lines and `erwin window list` output included; the coding guidelines keep titles out of the log for the same reason). App names stay where they explain a behaviour ("Firefox refuses the parking spot"). Give the reason for a decision, not "the user said" or "the user found". Measurements stay, with the setup described generically. No hook checks this: read your diff and commit message for it before committing.

## Fixing a bug

A fix built on a guessed cause gets in the way once the real cause turns up, and a fix put where it was easiest to write ends up strapped on (#43: a retry written before the cause, the lock screen, was known; the screen lock reached nine files before it got a port). So:

- **Diagnose first.** Find the cause and the evidence for it before writing a fix: the log, `erwin debug`, a repro. Look up the conditions involved (sleep, the lock screen, displays, an app that doesn't answer) in `devdocs/macos-behaviour.md` and the GitHub issues, closed ones included. When the evidence can't tell the possible causes apart, the first commit adds what tells them apart (a log line, a measurement), and the maintainer reproduces with it; the fix comes after.
- **Then find where the fix belongs, before writing code.** The plan (in `plans/`), and later the PR description, answers: which layer owns the decision; which existing port or type gives the facts it needs, or which new one and why; which controller decides and which effects it returns; which files change, and why each. Many files for one small fact means the fact has no home yet: give it one (a port, a type) instead of threading it through. `devdocs/architecture.md` is the map. If the fix doesn't fit it, discuss the approach with the maintainer before writing it (see "Every change fits the architecture" above).
- **Then the fix, test first.** The regression test follows from the confirmed cause and fails before the fix.
- **A bug only macOS shows is fixed once the check on real windows passes.** The fix may reach `main` before that: its PR says the fix is unverified and uses `Refs #<n>`, not `Fixes`, so the issue stays open until the check passes.

## Pull requests

Every change reaches `main` through a PR, from a branch in a worktree (`devtools/worktree <kind>/<name>`, kind `fix/`, `feature/`, `refactor/` or `docs/`). The full workflow, with the steps for review, push, merge and cleanup, is in `devdocs/workflow.md` ("Pull requests in full"); read it before opening or merging one. The rules that matter every time:

- A PR is one fix, one feature or one backlog item, its increments as commits. Split a PR off only where it saves review: moved code or a refactoring that stands alone (reviewed at `low`, so the feature's diff stays readable). A plan lists its PRs, not a PR per increment. Open it as a draft early (`gh pr create --draft`); mark it ready once `make check` and the review pass pass.
- The description carries the reasoning (problem, cause and evidence, where it sits in the architecture, tests, what was checked on real windows). Put `Fixes #<n>` in it.
- Run the `code-review` skill once per PR, with its number, when the PR is otherwise ready (not after each commit): `low` for a fix, a small follow-up or a refactoring, `medium` for a feature.
- One outward action (push, `gh` write) per Bash call. Push with the branch named: `git push -u origin <kind>/<name>`.
- Only the maintainer merges code ("Squash and merge"). A documentation-only PR the agent merges itself.

## Parallel agents

Two agents often work here at once, sharing one machine, one `main` checkout and one running `erwind`. Claim work by opening its draft PR (check `gh pr list` and `plans/` first), work in your own worktree, never switch the main checkout's branch, and agree before restarting `erwind` for a live check. Details: `devdocs/workflow.md` ("Parallel agents").

## Agentic engineering

The erwin development team wants to continuously improve the agentic engineering setup,
including harness engineering, guardrails, hooks, and automation.

The goal is maintaining code quality and resilience, and streamlining the workflow.

**Proactively offer tips and best practices.** When you notice a moment where a better harness
would have helped - a hook that would have caught something, a `CLAUDE.md` line that would have
prevented a wrong turn, a task worth splitting across parallel agents, a skill or subagent worth
defining, a plan worth writing first - say so briefly, in-line with the work. Don't wait to be
asked, and don't let it swallow the actual task.

Name the concrete trigger (what went wrong or nearly did) and the specific fix, and offer to
implement it. Not "use a hook", but "that `backend.` import slipped through; a rule would catch it - want me to add it?"

Harness pieces get added one at a time, when the need is felt - never inherited as a wall of config.
