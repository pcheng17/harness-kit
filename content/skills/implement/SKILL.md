---
name: implement
description: "Implement a scoped change test-first on the current branch. No ticket lifecycle, review, or PR."
disable-model-invocation: true
---

Implement the scoped change your caller describes: a brief, a spec, or a ticket. Your **caller** is whoever gave you this work: the user, or the agent that briefed you. When a playbook sent you here, its caller is yours. If you can't ask them mid-task, end your turn with the question.

This skill owns the change and the evidence that it works. Work in the current checkout, on the current branch. Everything around the change stays with your caller: worktrees and branches, pushing, PRs, review, and ticket state.

If your caller passes a ticket reference you haven't read yet, fetch it with its comments using the "fetch the relevant ticket" workflow in `docs/agents/issue-tracker.md`, then read its parent spec. Reading is all this skill does on the tracker.

List the **acceptance criteria** the change must meet, taken from the ticket, spec, or brief. When the source states none, propose them and confirm them with your caller alongside the seams.

Before writing code, read the coding standards the reviewer will hold the work to: the standards sources and smell baseline in step 3 of the `code-review` skill (`../code-review/SKILL.md`, relative to this skill's folder). Read that step only; review belongs to your caller. Write to those standards from the first slice.

## Method

A change to observable behaviour is built test-first. Load the `tdd` skill (on Claude Code, call the Skill tool with "tdd"; elsewhere, read its `SKILL.md`) and use it at pre-agreed seams. Before confirming seams, check each new type, view or factory the ticket names against the existing code, and propose reusing any existing artifact that already holds that data or behavior. Confirm the seams with your caller before writing the first test; seams the ticket or spec names explicitly count as agreed, except a ticket-named new type this check replaced.

Your caller can name a different method for work that is not a behaviour change:

- **Refactor** - run the tests covering the code first and record the green baseline; the tests stay unchanged and green throughout.
- **Performance** - record a measured baseline and a correctness check first; re-measure after each change and report the delta.
- **Prototype** - run experiments and label the result throwaway.

When a failing test first is impractical for a behaviour change, report the reason and the evidence you used in its place.

## Rules while building

When the spec and the existing code disagree, or the spec is silent on a decision the code sets no precedent for, stop and put the options to your caller with your recommendation.

Keep changes to what your caller asked. Collect anything you spot outside it in a **Noticed, not touched** list for the final message.

Build and run the relevant single tests regularly as you go. Commit each slice as a **save point** once it's green - the build passes and the tests covering it pass - and tidied by `tdd`'s refactor step, staging only that slice's files, so every commit on the branch is a working state. When a slice won't go green, `git restore` back to the last save point and rethink it rather than committing it broken. When the current branch is the repo's default branch, ask your caller before the first commit whether to branch or leave the work uncommitted.

Run the full test suite once all slices are in.

## Report

End with:

- **Changed** - what you built, by slice.
- **Evidence** - for each acceptance criterion, the command you ran in this session and its result. A criterion without evidence is listed as unverified.
- **Method** - any slice built without a failing test first, with the reason and the evidence used in its place.
- **Noticed, not touched** - if any.
