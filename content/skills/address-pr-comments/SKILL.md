---
name: address-pr-comments
description: "Discuss new and follow-up PR review comments, then commit agreed fixes and reply on their threads."
disable-model-invocation: true
---

# Address PR Comments

Work through a pull/merge request's unresolved review threads, and the **body findings** in its latest `review-pr` reviews, in **two phases**:

1. **Discuss**: Scan *every* unresolved thread and body finding, then walk them one at a time. For each, show the context, offer an analysis and a concrete suggestion, and get the user's decision. **No code is touched in this phase.**
2. **Execute**: Carry out the agreed plan. Make one commit per thread, push, then reply on each thread with a link to the commit that resolved it.

The commit reply is the handoff to `code-review`: it identifies a fix awaiting verification, not a closed thread. This skill leaves resolution to the reviewer.

## Reference doc

[REVIEW-THREADS.md](REVIEW-THREADS.md) - exact fetch/reply mechanics per platform (GitHub, GitLab). Read it before touching any platform API; don't guess at endpoints.

## 1. Identify the PR/MR and its review surface

If the user didn't name one, default to the PR/MR associated with the current branch. Confirm before proceeding if there's any doubt which one they mean. Use [REVIEW-THREADS.md](REVIEW-THREADS.md) to choose the review surface. Carry the PR/MR's host, project, and number into every thread lookup.

Do all work in a separate worktree on the PR/MR's branch. Unless the repo prescribes its own recipe, load the `worktree-slots` skill, take the worktree with its `scripts/wt.sh take <branch>` and `cd` to the path it prints last. Pull the latest. **Stop** if there are uncommitted changes (`git status --porcelain` is non-empty) and ask the user to commit or stash before continuing.

## 2. Fetch every thread and filter to candidates

On every run, fetch all review threads with their full comment history and resolution state (see [REVIEW-THREADS.md](REVIEW-THREADS.md)). Classify each thread from its history, oldest comment first:

1. **Resolved on the platform**: Skip.
2. **Awaiting verification**: A fix marker follows the latest actionable reviewer request, with no later reply that asks for more work or requests evidence needed to verify the fix. Skip until that happens; acknowledgements do not reset this state.
3. **Awaiting clarification**: A `Clarification requested:` reply asks the reviewer a question they have not answered. Skip until the reviewer answers it or changes the request.
4. **Actionable**: An open thread has an unaddressed request, including a regression on a reopened thread or a request that can proceed after a clarification answer. Include it even when the anchor is outdated or its file moved or disappeared. Locate the issue in the current code; if you cannot, discuss whether to ask the reviewer for clarification.

Distinguish fix markers from reviewer requests by their content, not by login: both agents may use the same account. Skip threads that contain no actionable request. Order candidates **oldest first** (by the thread's first comment), and summarize the latest request on each.

### Body findings

`review-pr` lists some findings only in its review body: pre-existing bugs, nits found after the first review, findings outside the diff, and findings its two models did not settle. Read the body of its latest full review and of any partial review posted after it (see [REVIEW-THREADS.md](REVIEW-THREADS.md)). A full review replaces everything before it; a partial one ran with one model and can miss findings. Take every finding, including those inside `<details>`, and merge duplicates. The lists of earlier and other open threads are links to threads you already have.

Check each body finding against the current code, since commits may have landed after the review, and drop the ones already fixed. Order the rest after the threads: `important`, then `pre_existing`, then `nit`.

If no threads and no body findings remain, report "No unresolved review comments to address" and stop.

## Phase A - Discuss (no code changes)

First, print a numbered summary so the user has the whole picture up front:

```
Found {N} unresolved threads and {M} body findings on {PR/MR ref}:

1. `{path}:{line}` - @{reviewer}: "{first ~80 chars}…"
2. `{path}:{line}` - @{reviewer}: "{first ~80 chars}…"
…

In the review body:
3. `{path}:{line}` - {severity}: "{first ~80 chars}…"
…
```

Then go through each candidate **one at a time**, in order. Discuss the `nit` body findings together as one batch, with a recommendation for each. For each candidate:

### a. Show the full context

- The current file path and line number, or the original location if the issue cannot be located
- The relevant code as it is now, or an explanation of what moved or disappeared
- The original reviewer's comment, any fix replies, and the latest actionable follow-up in context

### b. Offer analysis and a suggestion

- Explain what the reviewer is asking for.
- Suggest a concrete approach - what code to change and how, and for a change to observable behaviour, the seam its test goes at. If there are multiple reasonable approaches, describe the alternatives briefly.
- If the ask is ambiguous (an open question, a suggestion you'd contest, a nitpick with no obvious resolution, or anything with more than one reasonable interpretation), say so and suggest what you'd ask the reviewer.

### c. Ask the user what to do

Get an explicit decision using the active harness's structured question tool when available in the current mode (for example, `AskUserQuestion` in Claude Code, `request_user_input` in Codex, or `ask_user_question` in Pi). Otherwise ask in plain text and wait for the answer. If the caller cannot answer in this run, stop with the proposed decision instead of acting.

Present these options:

- **Apply**: Apply your suggestion as described.
- **Skip**: The user will handle it manually; leave the thread completely untouched (no code change, no reply). Don't re-ask about it later in this same run.
- **Reply to reviewer**: Draft a reply beginning with `Clarification requested:` and stating the question instead of changing code. The user approves the exact text.

Put your recommended option first and append `(Recommended)` to its label. This may be **Reply to reviewer** rather than **Apply** when the request is ambiguous or contested.

A body finding has no thread, so offer only **Apply** and **Skip** for it. Recommend **Skip** for a `pre_existing` bug whose fix would widen the PR, and suggest a separate issue.

The user provides a modified approach through the tool's automatic custom-answer path. Do not add `Modify approach`, `Other`, `Type something.`, or an equivalent option yourself when the structured tool supplies that path automatically.

### d. Record the decision

Store a plan entry per thread or body finding - enough to execute without re-deciding:

- `thread_id`, `path`, `line`, the first comment's reply target (see [REVIEW-THREADS.md](REVIEW-THREADS.md)), `reviewer_login`, and the approved request's comment ID and text. For a body finding: `path`, `line`, the finding's text, and the review's URL
- `action`: one of `change`, `skip`, `reply`
- `plan`: the agreed change description with the seam its test goes at, or the exact reply text

**Do not make any code changes during this phase.** Continue until every candidate has been discussed.

### e. Recap and confirm

Print the plan and get one confirmation before executing:

```
Plan for {PR/MR ref}:

Will change ({count}):
- `{path}:{line}` - {short plan}

Will reply to reviewer ({count}):
- `{path}:{line}` - {gist of reply}

Will skip ({count}):
- `{path}:{line}`
```

Use the structured question tool to ask the user to confirm before proceeding to Phase B when one is available; otherwise use a plain confirmation prompt.

## Phase B - Execute

Before implementing, check that the published head and approved threads still match the plan. If new commits or replies change the plan, discuss the affected threads again before acting.

Process the `change` entries one at a time, in file order:

### a. Implement

Make exactly the change the plan calls for - nothing beyond that thread's scope. Don't bundle unrelated cleanup into the fix.

Build it with the method in the `implement` skill (`../implement/SKILL.md`, relative to this skill's folder). Read its Method and Rules while building sections. A fix that changes observable behaviour gets its failing test first, at the seam the user approved in Phase A. The thread is the slice, and the commit below is its save point.

### b. Commit

One commit per thread or body finding. Follow this repo's/user's commit conventions, and format before committing with whatever this repo uses. The commit message should describe the change itself, not reference "PR comment #N" (that association lives in the reply, not the commit).

If a single commit incidentally also resolves another open candidate (common when two reviewers flag the same code), that's fine - reply to both threads with the same commit link in step d rather than making a redundant commit. Track `thread_id → commit_sha`.

If a change turns out to be unclear or the file has diverged from what the plan assumed, **stop and ask the user** - don't silently skip or guess.

### c. Push

Once all `change` commits are made, push the branch (regular push only - never force-push; if the remote has moved, rebase and push again, and if it still fails, stop and tell the user). Push **before** replying so the commit links in step d actually resolve. If rebasing rewrites a commit, update the thread-to-commit mapping to the pushed SHA.

### d. Reply with the resolving commit link

Body findings get no reply; the next review checks the pushed code. For threads, re-fetch each one before posting. If it was resolved or a new or edited actionable request changes what the approval covered, withhold the marker and report the pushed commit and changed thread. Otherwise reply **on that specific thread** (not a general PR comment) with a short message linking the commit:

> Addressed in <commit link>.

Get the exact reply mechanics and commit-link format for the host platform from [REVIEW-THREADS.md](REVIEW-THREADS.md). Post only for pushed commits. If posting fails, check the thread before retrying. Report any missing reply with its pushed SHA so it can be retried without making another fix commit.

### e. Send the clarification replies

For each `reply` thread, re-fetch it and post the user-approved clarification only if the thread is still open and no later message answers the question, posts the same question, or changes the request it refers to. On a failed write, check whether it landed before retrying.

## Wrap up

Summarize:

- **Addressed**: Each thread or body finding with its commit link
- **Replied to reviewer**: Each thread with the gist of the reply
- **Skipped**: Threads and body findings left untouched at the user's direction

Do **not** resolve/close any thread - that's the reviewer's call.

Park the slot with `wt.sh park` whenever you stop working in it, including when the run ends early or the user abandons it.
