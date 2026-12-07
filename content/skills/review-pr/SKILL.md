---
name: review-pr
description: "Playbook that runs a bounded review-and-fix loop on a PR or a local diff. It reviews, fixes confirmed findings, and re-reviews, for at most 3 reviews. It never merges."
argument-hint: "<PR/MR | ref>"
disable-model-invocation: true
---

# Review PR

This skill is a **playbook**. It sequences other skills and owns the loop around them, and each skill owns its own method. Skills are named by path, relative to this skill's folder. When a step names one, read its `SKILL.md` in full and follow it for that step only, then return here. A composed skill's own "stop" ends that step and returns here, unless it is a question for the user.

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

State the mode and its writes before the first review. In PR mode, wait for the user's go-ahead. It authorizes every write in the table on this PR/MR.

In PR mode, look up the PR/MR's head branch, then take its worktree with the `worktree-slots` skill (`../worktree-slots/SKILL.md`) unless the repo prescribes its own recipe. Take it again whenever a composed skill has parked it.

## The loop

Run at most **3 reviews**. A fix pass follows each review except the third. The third review's findings are reported, so every fix this playbook makes has been re-reviewed.

### 1. Review

Follow the `code-review` skill (`../code-review/SKILL.md`).

- **PR mode** - tell it the user invoked this playbook for the named PR/MR and approved publication. The first review covers the full diff. Later ones are re-reviews under its own scope rules.
- **Local mode** - run it report-only, with the ref as the fixed point.

This step is done when the review returns its aggregate report.

### 2. Triage

Sort every finding the review returned into one of three outcomes.

- **To the fix pass** - a confirmed or hard finding goes here. On a re-review, send only what the review says must change before merge, and put its optional notes in the report.
- **Disputed, or a judgement call** - substantiate it with a reproducing test, a failing command, or the code that shows it. Work in a scratch directory so the checkout stays clean. A substantiated finding goes to the fix pass. Otherwise list it in the report as unresolved and leave it unfixed.
- **A decision only the user can make** - ask about a spec gap or a contested trade-off.

For each fix that changes observable behaviour, name the seam its test goes at.

This step is done when every finding has one of those three outcomes. In Local mode, show the user the fix list with its seams and get one confirmation before fixing.

### 3. Fix

- **PR mode** - follow the `address-pr-comments` skill (`../address-pr-comments/SKILL.md`) end to end. The user decides each thread, then the skill makes one commit per thread, pushes, and replies. Afterwards, show the user any fix-pass findings that never became threads and get one confirmation. Build those with the `implement` skill's method (`../implement/SKILL.md`), one commit each, and push.
- **Local mode** - follow the `implement` skill (`../implement/SKILL.md`) for each finding on the confirmed fix list, one save point per finding.

### 4. Verify

Run the full test suite, and rerun each fixed finding's evidence. The reproducing test must pass and the failing command must succeed. When a fix's evidence still fails, repair it once with the `implement` skill's method as a follow-up commit, and push it in PR mode. If it fails again, list it in the report as unresolved.

Then start the next review at step 1.

## Stop

Stop at the first of these.

- **Clean** - triage sends nothing to the fix pass. In PR mode, no open thread still needs work either.
- **No change** - a fix pass made no commit, so another review would see the same head.
- **Blocked** - a finding needs a decision or access the user can't give in this run.
- **Budget** - the third review has reported.

In PR mode, park the slot with the `worktree-slots` skill's `wt.sh park`. Approval and merge belong to the human.

## Report

- The mode, the reviews run, and which stop ended the run.
- For each review, the findings by axis and where triage sent each.
- The fix commits, with the evidence rerun in step 4.
- In PR mode, the thread outcomes with links.
- **Unresolved** - every finding not fixed, with the reason.
