---
name: code-simplification
description: Behaviour-preserving tidy of a diff, on request.
disable-model-invocation: true
---

Simplify the code changed since a fixed point without changing what it does. Simpler means a reader understands it faster, not fewer lines.

## Process

### 1. Pin the scope

Use the fixed point the caller passed (e.g. `origin/main`); if none was passed, ask. The scope is the non-test code in `git diff <fixed-point>...HEAD`, uncommitted changes, and untracked files (`git status --short`). Code outside that stays as it is; note anything worth changing there for the report.

Record the baseline: run the full test suite, the build, and the linter. The tests must be green to start; if they're red, stop and report.

### 2. Find candidates

Match the scope against:

- The **smell baseline** in step 3 of the `code-review` skill (`../code-review/SKILL.md`, relative to this skill's folder). Read that list; don't run the review.
- Readability signals: nesting 3+ levels deep (→ guard clauses), nested ternaries, boolean flag parameters, dead code and commented-out blocks, comments that restate the code, redundant casts or type assertions.

A documented repo standard overrides both lists.

Rank the candidates by payoff and keep about the top 5; list the rest under **Noticed, not touched**. "No changes worth making" is a valid result: report it and stop.

### 3. Read the fence

Before changing or deleting each candidate, apply **Chesterton's Fence**: say what it's responsible for, what calls it and what it calls, which tests pin its behaviour, and why it was written this way. For code that predates the fixed point, the why comes from `git log -L` or `git blame`; for code new in this change, from the ticket or spec. A candidate that predates the fixed point stays as it is if you can't state its reason. An abstraction that is new in this change (a helper, layer, interface, or indirection) stays as it is too: report it as a candidate for the user to decide on, with the case for collapsing it.

### 4. Keep modules deep

Simplify toward **deep modules**, in the vocabulary of the `codebase-design` skill (`../codebase-design/SKILL.md`):

- The **interface** stays fixed for anything that predates the fixed point, any seam the caller says was agreed, and anything a test calls. An interface new in this change and called only by other code in the change can be reshaped or collapsed once the user agrees (step 3). An extracted helper is private to the module it came from.
- To remove a layer, apply the **deletion test**: inline a pass-through whose deletion makes complexity vanish; keep one that concentrates complexity for its callers.

### 5. Apply one at a time

For each simplification: make the edit, run the tests covering it, and if they go **red**, undo that edit and move on to the next candidate. When the branch is built in save points (as `implement` does), commit each green simplification on its own, separate from feature commits, and undo a red one with `git restore`. Test files, including ones added in this change, stay byte-for-byte unchanged; a simplification that needs a test edit has changed behaviour, so undo it. Error handling, validation, and logging keep their current behaviour.

### 6. Check the whole

Rerun the full test suite, the build, and the linter: tests green, and no build or lint failure the baseline didn't have. Then reread the simplified code end to end and undo any change that reads worse than what it replaced (`git revert` its commit if it has one).

### 7. Report

- **Applied**: Each simplification, with file and the reason it's simpler.
- **Rejected**: Each candidate left alone and why (fence unexplained, went red, would widen an interface).
- **For you to decide**: Each new abstraction from step 3, and the case for collapsing it.
- **Noticed, not touched**: Candidates past the cap, and anything worth changing outside the scope.
