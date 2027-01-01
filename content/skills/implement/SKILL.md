---
name: implement
description: "Implement a scoped change test-first on the current branch. It leaves the ticket, review, and PR to the caller."
disable-model-invocation: true
---

Implement the scoped change your caller describes in a brief, a spec, or a ticket. Your **caller** is whoever gave you this work, either the user or the agent that briefed you. When a playbook sent you here, its caller is yours. If you can't ask them mid-task, end your turn with the question.

This skill owns the change and the evidence that it works. Work in the current checkout, on the current branch. Your caller owns everything around the change: worktrees, branches, pushing, PRs, review, and ticket state.

If your caller passes a ticket reference you haven't read yet, fetch it with its comments using the "fetch the relevant ticket" workflow in `docs/agents/issue-tracker.md`, then read its parent spec. This skill only reads the tracker.

List the **acceptance criteria** the change must meet, taken from the ticket, spec, or brief. When the source states none, propose them and confirm them with your caller alongside the seams.

Before writing code, read the coding standards the reviewer will hold the work to. They are the standards sources and smell baseline in step 3 of the `code-review` skill (`../code-review/SKILL.md`, relative to this skill's folder). Read that step only, because review belongs to your caller. Write to those standards from the first slice.

## Method

Build a change to observable behaviour test-first. Follow the `tdd` skill (`../tdd/SKILL.md`) at pre-agreed seams. Before confirming seams, check each new type, view or factory the ticket names against the existing code, and propose reusing any existing artifact that already holds that data or behavior. Confirm the seams with your caller before writing the first test. Seams the ticket or spec names explicitly count as agreed, except a ticket-named new type this check replaced.

Your caller can name a different method for work that is not a behaviour change.

- **Refactor**: Run the tests covering the code first and record the green baseline. The tests stay unchanged and green throughout.
- **Performance**: Record a measured baseline and a correctness check first. Re-measure after each change and report the delta.
- **Prototype**: Run experiments and label the result throwaway.

When a failing test first is impractical for a behaviour change, report the reason and the evidence you used in its place.

## Rules while building

When the spec and the existing code disagree, or the spec is silent on a decision the code sets no precedent for, stop and put the options to your caller with your recommendation.

Keep changes to what your caller asked. Collect anything you spot outside it in a **Noticed, not touched** list for the final message.

Build and run the relevant tests as you go. Commit each slice as a **save point** after the build and its tests pass and you finish the `tdd` refactor step. Stage only the changes you made for that slice, even in files with other edits. Preserve unrelated staged changes without including them in the commit.

If a slice won't go green, undo only changes you made for that slice and rethink it. If you can't isolate your changes for a commit or a rollback, leave the checkout and index unchanged and tell your caller what is blocked.

When the current branch is the repo's default branch, ask your caller before the first commit whether to branch or leave the work uncommitted.

Run the full test suite once all slices are in.

## Report

End with these sections.

- **Changed**: What you built, by slice.
- **Evidence**: For each acceptance criterion, the command you ran in this session and its result. List a criterion without evidence as unverified.
- **Method**: Any slice built without a failing test first, with the reason and the evidence used in its place.
- **Noticed, not touched**: Include it if you collected any.
