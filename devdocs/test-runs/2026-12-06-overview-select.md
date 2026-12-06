# 2026-12-06: selecting a card in the overview with the pointer

A run between releases, for the row that selecting a card with the pointer adds (PR #234); the
other rows weren't run.

- Date: 2026-12-06
- macOS: 27.2
- Build: the branch `feature/overview-hover-select` at 36a28fc, as a development `Erwin.app`
  signed with a self-made identity, at a path new to macOS (a worktree)
- Displays: the built-in display alone
- Skipped contexts: two displays; displays side by side
- How: on the windows in daily use; the trackpad swipes, the pointer and the hotkeys by hand; the
  look and the feel judged by eye, not step by step

| Id | Result | Notes |
|---|---|---|
| OVERVIEW-SELECT | partly run, pass | Tried by hand, twice: moving the pointer onto a card moved the border and lifted the card, and a click closed into it; Esc went back; sideways swipes and a swipe down closed the overview as before. It looked and felt right. Not checked one by one against the row's steps, and the log shows none of these after a selection: a swipe down into the selected card, `hide` and `toggle` from a hotkey, the gap, `workspace focus`, a short swipe down, and nothing with a second display. |

The pointer's drift for the threshold: the pointer sampled every 10 ms while `log.level` was
`info`, matched against the log's openings. In the six openings followed by Esc or a sideways
swipe, the pointer didn't move at all after the fingers lifted; the openings followed by a
selection showed only the deliberate move. Recorded in `devdocs/macos-behaviour.md` (Events and
taps); the 24-point threshold stays.
