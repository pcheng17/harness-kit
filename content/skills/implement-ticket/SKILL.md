---
name: implement-ticket
description: "Playbook that takes one ticket to an open PR, then stops for human review. It takes a worktree, implements, runs one review pass, and opens the PR."
argument-hint: "<ticket reference or spec> [no-pr]"
disable-model-invocation: true
---

# Implement ticket

This skill is a **playbook**. It sequences other skills and owns the lifecycle around them, and each skill owns its own method. Skills are named by path, relative to this skill's folder. When a step names one, read its `SKILL.md` in full and follow it for that step only, then return here. Advance only when the step meets its completion criterion. If the composed skill needs a decision, ask the user and wait. If a blocker prevents the step from completing, stop the playbook and report the blocker.

Your **caller** is the user who invoked this playbook. If you can't ask them mid-task, end your turn with the question.

## Steps

### 1. Read the ticket

Fetch the ticket with its comments using the "fetch the relevant ticket" workflow in `docs/agents/issue-tracker.md`. If that file is missing, tell the user to run `/setup-pcheng-skills`. Then read the ticket's parent spec and any blocking tickets. If a blocker is still open, stop and tell your caller which one. Read an approved spec passed in place of a ticket the same way. This step is done when you have read the ticket, its spec, and the state of each blocker.

### 2. Fix the acceptance criteria and scope

List the acceptance criteria and what is out of scope, from the ticket and spec. Put each material ambiguity to your caller with your recommendation. This step is done when you could check every criterion with a command or an observation.

### 3. Take a worktree

Work in a separate worktree on a branch named after the ticket, for example `<number>-<short-slug>`. Unless the repo prescribes its own recipe, use the `worktree-slots` skill (`../worktree-slots/SKILL.md`). Take the worktree with its `scripts/wt.sh take <branch>` and `cd` to the path it prints last. Where neither a repo recipe nor that skill is available, branch from a freshly fetched `origin/main`.

### 4. Implement

Follow the `implement` skill (`../implement/SKILL.md`) with the ticket, spec, and the criteria from step 2. Pass its questions, seam confirmation included, to the user. It commits its save points to this branch. This step is done when its report shows a green full suite and evidence for every acceptance criterion it could check. When the report lists a criterion as unverified, tell your caller why it can't be checked here, and carry it into the step 8 report.

### 5. Review once

Follow the `code-review` skill (`../code-review/SKILL.md`), report-only. Pass it the fixed point, which is the remote `main` the worktree branched from, for example `origin/main`. Pass the ticket and its spec as the spec source. This step is done when the review returns its aggregate report.

### 6. Fix the findings

Fix every finding the review reports, using the `implement` skill's method, each fix its own save point. Treat overbuilt code (Speculative Generality, Middle Man, Lazy Element) like any other finding. Fix a disputed finding once you substantiate it with a test or the code that shows it. Otherwise list it in the report as unresolved.

When any fix changes behaviour, give the fix commits' diff to one fresh Correctness reviewer, briefed as in `code-review` step 4, and fix what it finds. Run at most **2** such re-checks. Fix what the second finds and list those fixes in the report as not re-checked. This step is done when the full suite is green on the last fix.

### 7. Open the PR

Skip this step when your caller said `no-pr`. Push the branch and use the `pr` skill (`../pr/SKILL.md`) to shape the PR body. Include the ticket's closing keyword where the tracker supports one, for example `Closes #N`. Open the PR against the base the worktree branched from. This step is done when you have the PR's link.

### 8. Park and report

Park the slot with `wt.sh park` whenever you stop working in it: once the PR is open, or when the work is abandoned or no PR is wanted, or when a blocker ends the run.

Report these items.

- The PR link, or that you opened none.
- What changed, and the evidence for each acceptance criterion.
- Deviations from the ticket or spec, unverified criteria, unresolved findings, and blockers.
- The **Noticed, not touched** list, if any.
- That you parked the slot. `wt.sh take <branch>` resumes it and `wt.sh prune` reclaims disk.
- A suggestion to run `/retro` if the session felt bumpy.

Then stop. The human starts any further review, approval, and merge.
