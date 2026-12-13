---
name: worktree-slots
description: "Worktree slots: reusable numbered git worktrees with warm build output. Use when taking a worktree for a branch, parking one when you stop working in it, or pruning worktrees to reclaim disk."
---

Linked worktrees live in numbered **slots** beside the primary checkout: `~/dev/foo` gets `~/dev/foo-wt-00`, `~/dev/foo-wt-01` and so on. A slot's path never changes, so its build output stays configured and warm when a later branch reuses it.

In a bare layout (a bare git dir such as `~/dev/foo/.bare` or `~/dev/foo.git` with worktrees beside it), slots sit beside the bare dir and take the repository's name: `~/dev/foo/foo-wt-00` or `~/dev/foo-wt-00`. The bare dir stands in for the primary checkout but is never a slot or legacy worktree, and slots fetch submodules from their `.gitmodules` remotes.

Run `scripts/wt.sh` in this skill's folder, from anywhere inside the repository (the primary checkout or any worktree), e.g. `~/.claude/skills/worktree-slots/scripts/wt.sh take my-branch` (`~/.agents/skills/worktree-slots/scripts/wt.sh` on Pi and Codex).

## Slot states

| State | Meaning | `take` |
| --- | --- | --- |
| Free | detached, unlocked, clean | reuses it |
| Done | on a branch whose PR is merged, unlocked, clean | reuses it and deletes that local branch |
| Busy | locked, uncommitted changes (submodules included), or a branch with an open, closed or no PR | skips it |

A slot parked before the base learned to ignore some build or tool output shows those files as untracked. So when a detached, unlocked slot's only changes are untracked files, `take` moves it to `origin/<base>` and keeps it there only if that leaves it clean. It never moves a slot that has commits the base lacks or a rebase, bisect, merge, cherry-pick or revert under way. `take` prints why it skips each detached slot.

A branch counts as merged only when `gh` reports a merged PR for it (squash merges hide the branch from git), so without an authenticated `gh` every slot on a branch stays busy.

## Subcommands

- `take <branch>` puts the branch in a slot and prints the slot path on the last line of stdout; `cd` to the path this take prints, since the same branch can land in a different slot on each take. It reuses the lowest free slot, then the lowest done slot, and otherwise creates the lowest missing slot, cloning submodules from the primary checkout. A branch only on origin is checked out tracking `origin/<branch>`, and a new branch starts at `origin/<base>`. An existing local branch is fast-forwarded to `origin/<branch>` when strictly behind it and is otherwise checked out as it is, with a warning if the two have diverged. A branch already checked out somewhere just prints that path. The slot is locked with the branch name as the reason.
- `take --detach <ref>` checks out the commit `<ref>` names in a slot, detached and without creating a branch, e.g. a PR's head. It resolves `<ref>` in the directory you run it from, so per-worktree refs such as `FETCH_HEAD` work. It picks the slot as `take <branch>` does, prints the path last, and locks the slot so it stays busy until parked.
- `park [path]` frees a slot (default: the one you are in) as soon as you stop working in it (its PR is opened, its findings are reported, or the work is abandoned), so the next `take` can reuse it: it detaches at `origin/<base>` and unlocks, keeping the local branch. Park your own slots without waiting to be asked; to return to the branch later, `take` it again. It refuses the primary checkout and a tree with uncommitted changes.
- `prune [--keep k]` reclaims disk. It removes free and done slots, highest-numbered first, keeping the lowest `k` free ones. It also removes **legacy** worktrees (any other linked worktree that is a sibling of the primary checkout, such as an older `../<repo>-<branch>`) that are unlocked, clean and on a branch whose PR is merged, and prints why it keeps each other one; `--keep` does not apply to them. It deletes the branch of each slot or legacy worktree it removes, and each local branch not checked out anywhere whose tip a merged PR from the same repository holds (none open); it lists the other branches not checked out anywhere. Other worktrees are never touched.

## Base branch

The base is origin's default branch, read from `origin/HEAD` or else asked of origin. Set `WT_BASE_BRANCH` to override it, e.g. when a repo's PRs target another branch. `prune` never removes a slot or legacy worktree on the base branch.

## Concurrency

Runs of `take`, `park` and `prune` in one repository are serialised by a lock in its git common dir (`.git/wt-slots.lock`, or in the bare dir), so concurrent sessions never pick, park or remove the same slot; `list` takes no lock. A run that finds the lock held prints `worktree: waiting for <lock>` once to stderr and blocks; after `WT_LOCK_TIMEOUT` seconds (default 1800) it fails naming the lock. `take` drops the lock once its slot is locked, before the setup hook. It is a kernel file lock, taken with `flock` or, where that is missing (stock macOS), `perl`, so every run shares it and it is dropped however a run ends; with neither on `PATH`, `take`, `park` and `prune` refuse to run.

## Per-repo setup hook

When `take` creates a new slot (not when it reuses one) and the slot has an executable `.worktree-setup` at the repo root, it runs that file with the slot as the working directory, e.g. to configure a build. The slot is locked before the hook runs; if the hook fails, `take` fails naming the slot, which stays held for the branch. Fix the cause and run `./.worktree-setup` in the slot yourself; a second `take` of the branch only prints the path.

## Disk warning

Creating a slot and `list` warn when the slots together exceed `WT_WARN_GIB` GiB (default 100).
