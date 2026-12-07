---
name: review-pr
description: "Playbook: bounded review-and-fix loop on a PR or a local diff - review, fix confirmed findings, re-review, at most 3 reviews. Never merges."
argument-hint: "<PR/MR | ref>"
disable-model-invocation: true
---

# Review PR

A **playbook**: it sequences other skills and owns the loop around them; each skill owns its own method. Skills are named by path, relative to this skill's folder. When a step names one, read its `SKILL.md` in full and follow it for that step only, then return here. A composed skill's own "stop" ends that step and returns here, unless it is a question for the user.

Your **caller** is the user who invoked this playbook. If you can't ask them mid-task, end your turn with the question.

## Modes

What your caller passed picks the mode, and the mode fixes what this run writes.

| | **PR mode** | **Local mode** |
| --- | --- | --- |
| Input | a named PR/MR | a ref, or nothing |
| Where | a worktree on the PR/MR's branch | the current checkout |
| Review | `code-review`, publishing | `code-review`, report-only |
| Fix | `address-pr-comments` | `implement` |
| Writes | review threads posted, replied to, resolved and reopened; commits; pushes | local commits only |

State the mode and its writes before the first review. In PR mode, wait for the user's go-ahead: it is their authorization for every write in the table on this PR/MR.

In PR mode, look up the PR/MR's head branch, then take its worktree with the `worktree-slots` skill (`../worktree-slots/SKILL.md`) unless the repo prescribes its own recipe. Take it again whenever a composed skill has parked it.

## The loop

Run at most **3 reviews**. Each review is followed by a fix pass, except the third: its findings are reported, so every fix this playbook lands has been re-reviewed.

### 1. Review

Follow the `code-review` skill (`../code-review/SKILL.md`).

- **PR mode** - tell it the user invoked this playbook for the named PR/MR and approved publication. The first review covers the full diff; later ones are re-reviews under its own scope rules.
- **Local mode** - report-only, with the ref as the fixed point.

Done when its aggregate report is in hand.

### 2. Triage

Sort every finding the review returned:

- **To the fix pass** - a confirmed or hard finding. On a re-review, only what the review says must change before merge; its optional notes go in the report.
- **Disputed, or a judgement call** - substantiate it with a reproducing test, a failing command, or the code that shows it, working in a scratch directory so the checkout stays clean. Substantiated, it goes to the fix pass; otherwise it goes in the report as unresolved, unfixed.
- **A decision only the user can make** (a spec gap, a contested trade-off) - ask.

For each fix that changes observable behaviour, name the seam its test goes at.

Done when every finding has one of those three outcomes. In Local mode, show the user the fix list with its seams and get one confirmation before fixing.

### 3. Fix

- **PR mode** - follow the `address-pr-comments` skill (`../address-pr-comments/SKILL.md`) end to end: the user decides each thread, then one commit per thread, push, and reply. Afterwards, show the user any fix-pass findings that never became threads and get one confirmation; build those with the `implement` skill's method (`../implement/SKILL.md`), one commit each, and push.
- **Local mode** - follow the `implement` skill (`../implement/SKILL.md`) for each finding on the confirmed fix list, one save point per finding.

### 4. Verify

Run the full test suite, and rerun each fixed finding's evidence: the reproducing test passes, the failing command succeeds. When a fix's evidence still fails, repair it once with the `implement` skill's method as a follow-up commit (pushed, in PR mode); if it fails again, it goes in the report as unresolved.

Then start the next review at step 1.

## Stop

Stop at the first of:

- **Clean** - triage sends nothing to the fix pass. In PR mode that also means no open thread still needs work.
- **No change** - a fix pass landed no commit, so another review would see the same head.
- **Blocked** - a finding needs a decision or access the user can't give in this run.
- **Budget** - the third review has reported.

In PR mode, park the slot with the `worktree-slots` skill's `wt.sh park`. Approval and merge are the human's.

## Report

- the mode, the reviews run, and which stop ended the run
- per review: findings by axis, and where triage sent each
- fix commits, with the evidence rerun in step 4
- thread outcomes (PR mode), with links
- **Unresolved** - every finding not fixed, with the reason
