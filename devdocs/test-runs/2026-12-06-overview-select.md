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
| OVERVIEW-SELECT | partly run, pass | Tried by hand: moving the pointer onto a card moved the border and lifted the card, and closing went where the border was; it looked and felt right. Not checked one by one against the row's steps, and nothing with a second display. The pointer's drift as three fingers lift after a swipe up wasn't measured (`log.level` was `warning`, so the log didn't show when the overview opened); the 24-point threshold stays unmeasured, and caused no surprise in use. |
