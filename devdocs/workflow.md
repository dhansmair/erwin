# Pull request workflow: the rarer steps

CLAUDE.md (Pull requests) has the short rules; this page has the full workflow and the steps needed once in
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

## Pull requests in full

- **Work on a branch in a worktree:** `devtools/worktree <kind>/<name>`, with `fix/`, `feature/`, `refactor/` or `docs/` as the kind. It makes the branch from `main` in `../erwin-<name>`, copies the main checkout's `local.mk` (git-ignored) into it and builds once. Without `local.mk`'s `SIGN_ID`, `make build` there makes no signed `Erwin.app`, and an `erwind` restarted from that build needs the Accessibility permission again. The pre-commit hook and `make check` build `erwind` but not `Erwin.app`, which `erwin restart` would then refuse as older than its `erwind`; `devtools/erwin-use` runs `make build` in a checkout before switching to it. The main checkout stays on `main`, so no other agent and not the maintainer is moved to another branch.
- **Increments are commits, a PR is the unit of review.** Each increment is a commit that builds, is tested and documented; the pre-commit hook runs the deterministic checks (format, lint, build, tests) on each, so a commit needs no review of its own. The `code-review` skill runs once per PR and costs the same fixed context every time, so a PR holds one fix, one feature or one backlog item, with all its increments. Split a PR off only where it makes review cheaper or safer: moved code, or a refactoring that stands alone (`low`), so the feature's diff isn't inflated by it; or a feature too big to review at once, each part working on its own. Merge `main` into the branch when it moves.
- **Open it as a draft early** (`gh pr create --draft`), so parallel work can see it. Mark it ready once `make check` passes, the review pass is done (see "Review a feature once it works"), and, for anything that moves windows, the check on real windows has passed or the description says it hasn't (see Fixing a bug); it then waits for review. Ask for CI (`run-check`) when a fresh checkout is worth it: a change to the build, the Makefile, `Package.swift` or the toolchain, or a commit the hook didn't check.
- **The description carries the reasoning:** the problem; for a fix, the cause and its evidence; where the change sits in the architecture, and why there; the tests; what was checked on real windows and what wasn't. The reviewer shouldn't have to rebuild it from the commits.
- **Review it yourself first, once:** when the PR is otherwise ready (the increments in, the review pass done, the check on real windows run), run the `code-review` skill on it and deal with what it finds before asking for a review. Not after each commit: fixes for its findings go in as commits without a second run, unless they change the design. Run it with the PR number (`code-review medium <n>`): from the main checkout, which stays on `main`, it would review the last commit on `main` instead.
- **PRs are squash merged, so don't rewrite a branch for tidiness.** The squash leaves one commit on `main`, so a branch keeps its commits as they came, detours included. The PR's title and description become that commit's story; put `Fixes #<n>` in the description.
- **Restack a stacked PR by rebasing, once the PR below it is squash merged**, not by merging `main`: the steps are in `devdocs/workflow.md`. It is the one case for a force-push; `.claude/settings.json` asks before each one.
- **One outward action per Bash call.** Run each push and each `gh` write in a call of its own, apart from local work: a permission check that blocks one refuses the whole command, and the local steps with it.
- **Push with the branch named**, from the worktree: `git push -u origin <kind>/<name>` (later `git push origin <kind>/<name>`). `.claude/settings.json` allows exactly these for the four kinds, so they run without asking; a bare `git push`, or `git -C <path> push`, matches no rule and asks.
- **Only the maintainer merges code,** with "Squash and merge". The agent stops at a ready PR. A documentation-only PR the agent opens ready (not as a draft), checks its diff for personal details, and merges itself (its `check` is skipped unless asked for, which counts as passed): `gh pr merge <n> --squash --delete-branch`, then the steps below. `Fixes #<n>` closes the issue on merge. **Wait until the merge is complete before cleaning up:** `gh pr merge` can refuse (a check not yet reported) without failing loudly, so check that `gh pr view <n> --json state` says `MERGED` and that the change is on `main` after `git pull`, and only then remove the worktree and the branch; deleting the branch of an unmerged PR closes it. After the merge: `git pull` in the main checkout, then `make build` and `erwin restart` there, so the `erwin` on the PATH and the running `erwind` are `main`'s; then remove the worktree and the branch, locally and on GitHub.

## Parallel agents

Two agents often work in this repository at once (for example one on a feature, one on the refactoring backlog), sharing one machine, one checkout of `main` and one running `erwind`. What has worked:

- **Claim before starting.** Before working on a `devdocs/REFACTORING.md` item or a feature, check the open PRs (`gh pr list`) and `plans/` for overlap, and say which files the two pieces of work share. Claim the work by opening its draft PR, titled after the item.
- **Each agent works in its own worktree** (see Pull requests). Two agents in one checkout get in each other's way: the pre-commit hook stashes the other agent's unstaged edits while it checks (and a write meanwhile can make the stash pop conflict), it compiles the other agent's untracked files, and edits to the same file get mixed into one commit. Never switch the main checkout to another branch: that changes files under whoever works there.
- **Builds in a worktree don't update the `erwin` on the PATH**, which is usually the main checkout's `.build/debug/erwin`. Don't remove a worktree while its agent may still be running in it. If the running `erwind` was started from a worktree, `make build` and `erwin restart` from the main checkout before removing it: its binary lives in the worktree. After a PR merges, the other agent rebases and re-reads the files that changed before editing them.
- **A squash merge gives new hashes.** After a PR is squash merged, `git branch -d <name>` may say the branch is "not fully merged" although every commit is there. Check with `git diff <name> main` before using `-D`.
- **One `erwind` at a time.** `erwin restart` starts the `erwind` next to the `erwin` you run, so a restart from a worktree replaces the shared one (and a restart from `main` replaces the worktree's). An older build can't read a state file that names a newer layout and starts afresh, which can leave windows parked: go back with `erwin stop` from the newer build, then `erwin start` from the older one. The same goes for a newer state file version. Agree before restarting `erwind` for a live check.

## Tooling notes

- **Run the pieces by hand:** `.build/debug/erwin start` (log in `~/.erwin/erwin.log`), then `.build/debug/erwin window list`. After `make build`, run `erwin restart`: a running `erwind` keeps the old code. Restart keeps every window where it is; `stop` puts windows back. `ERWIN_SOCKET=/tmp/x.sock` uses another socket.
- **`erwind` tiles your windows as soon as it has permission.** Stopping it puts every window back; a crash or `kill -9` leaves other workspaces' windows parked until the next `erwin start`. `erwin tiling off` leaves windows alone.
- macOS has no `timeout`. To bound a command that might hang, use `perl -e 'alarm N; exec @ARGV' <command>`.
- **Install SwiftLint with `devtools/install-swiftlint`**, not Homebrew: it puts CI's version, the portable build, in `~/.local/bin`, while Homebrew's formula needs a full Xcode where it has no bottle (a new macOS). Without full Xcode, plain `swiftlint` crashes looking for sourcekitd; `make lint` and the pre-commit hook set `TOOLCHAIN_DIR=/Library/Developer/CommandLineTools`.
- **Pre-commit** (`.pre-commit-config.yaml`) is installed in `.git/hooks`. Every commit is checked for conflict markers. One that touches Swift files also formats them, then runs format lint, SwiftLint and the tests, and is blocked at the first that fails. A commit blocked by formatting leaves the formatted files in the working tree: stage them and commit again. Don't bypass it with `--no-verify`.
- **CI** (`.github/workflows/check.yml`) runs `make check` on a macOS runner only when asked: on a PR labelled `run-check`, or by hand (`gh workflow run check --ref <branch>`). Otherwise `check` is skipped, which counts as passed. Why, and the SwiftLint pin it uses: `devdocs/workflow.md`.
