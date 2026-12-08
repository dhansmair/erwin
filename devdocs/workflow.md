# Pull request workflow: the rarer steps

CLAUDE.md (Pull requests) has the workflow used every day; this page has the steps needed once in
a while.

## Restacking a stacked PR

Restack a PR stacked on another by rebasing, once the PR below it is squash merged. `main` then
holds the lower branch's changes under a new hash, and merging `main` into the upper branch
conflicts wherever the upper branch changed the lower one's files. Replay only the upper branch's
own commits onto `main` instead:

1. `git fetch origin`
2. `git rebase --onto origin/main <lower tip> <kind>/<name>`, where `<lower tip>` is the lower PR's
   last commit: `gh pr view <lower PR> --json headRefOid -q .headRefOid`, which works after its
   branch is deleted.
3. Check that `git diff origin/main...HEAD` shows only the upper PR's work, and run `make check`.
4. `git push --force-with-lease origin <kind>/<name>`, then set the PR's base to `main`:
   `gh pr edit <n> --base main`.

This is the one case for a force-push; `.claude/settings.json` asks before each one. Restack the
next PR up the same way when this one is merged.

## CI on demand

`.github/workflows/check.yml` runs `make check` in a fresh checkout on a macOS runner only when
asked:

- on a PR labelled `run-check` (`gh pr edit <n> --add-label run-check`): every push runs it again
  while the label is there, and removing the label skips it;
- by hand: `gh workflow run check --ref <branch>`.

Otherwise its `check` is skipped, which counts as passed, so a PR doesn't wait for a runner: hosted
macOS runners are often queued for long, and the pre-commit hook runs the same checks. Ask for it
when a fresh checkout is worth it: a change to the build, the Makefile, `Package.swift` or the
toolchain, or a commit the hook didn't check.

CI uses the SwiftLint that `devtools/install-swiftlint` pins. When SwiftLint changes, change the
pin there and run the script locally.
