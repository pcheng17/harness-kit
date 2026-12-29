---
name: address-pr-comments
description: "Fix the clear PR review comments, ask the user about the rest, then commit the fixes and reply on their threads."
disable-model-invocation: true
---

# Address PR Comments

Work through a pull/merge request's unresolved review threads, and the **body findings** in its latest `review-pr` reviews, in **two phases**:

1. **Triage**: Scan *every* unresolved thread and body finding, and sort each into **clear** or **needs a decision**. Get the user's decision on the second kind only. **No code is touched in this phase.**
2. **Execute**: Carry out the plan. Make one commit per thread, push, then reply on each thread with a link to the commit that resolved it.

The commit reply is the handoff to `code-review`: it identifies a fix awaiting verification, not a closed thread. This skill leaves resolution to the reviewer.

## Attended or unattended

A run is **attended** unless its invocation includes `--unattended`, which means that nobody can answer during the run. An unattended run follows the same steps with these differences:

- Post each question for the user on its thread, as described in [Phase B, step e](#e-post-the-replies), and carry on with the clear threads.
- A body finding has no thread to hold a question. Fix it if it is clear, and otherwise list it in the wrap-up.
- Stop before changing anything if the local branch has commits that its remote branch lacks. They are the user's to push.
- When the `implement` skill needs an answer from its caller that the plan doesn't give, the thread needs a decision.
- Wherever else a step has you ask or confirm with the user, stop and report the reason instead.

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
4. **Awaiting the user**: A `Decision needed:` reply asks the user a question, and no answer, fix marker, or `Clarification requested:` reply follows it. In an unattended run, skip until the user answers or the reviewer changes the request. In an attended run, include it and ask the user now.
5. **Declined**: The user's latest reply on the thread says to leave it alone, whether or not a question was asked. Skip until the reviewer makes a new request.
6. **Actionable**: An open thread has an unaddressed request, including a regression on a reopened thread or a request that can proceed after a clarification answer. Include it even when the anchor is outdated or its file moved or disappeared. Locate the issue in the current code; if you cannot, the thread needs a decision.

Distinguish fix markers from reviewer requests by their content, not by login: both agents may use the same account. If none of states 1 to 5 applies, a clarification that the reviewer answered without asking for a change is a candidate that needs a decision: the user can accept the code as it is and resolve the thread. Skip other threads that contain no actionable request.

The user's **answer** is a later reply in their own words. The agents may post from the user's login, so none of these is an answer: a marker from this list, a reply signed by `review-pr`, or a reply that reads as a reviewer's verdict. If you can't tell who wrote a reply, treat the question as unanswered. A reply that only defers the decision is not an answer either.

Read a reviewer's "Still open at <sha>" by the thread's state:

- **Awaiting verification**: It asks for more work, and so does a `review-pr` reply that says "needs a human".
- **Awaiting clarification**: Any `review-pr` reply is the reviewer's answer. The answer itself is in the evidence below the first line.
- **Awaiting the user, or declined**: A reply that only repeats the request or adds evidence for it is not a new or changed request.

Order candidates **oldest first** (by the thread's first comment), and summarize the latest request on each.

### Body findings

`review-pr` lists some findings only in its review body: pre-existing bugs, nits found after the first review, findings outside the diff, and findings its two models did not settle. Read the body of its latest full review and of any partial review posted after it (see [REVIEW-THREADS.md](REVIEW-THREADS.md)). A full review replaces everything before it; a partial one ran with one model and can miss findings. Take every finding, including those inside `<details>`, and merge duplicates. The lists of earlier and other open threads are links to threads you already have.

Check each body finding against the current code, since commits may have landed after the review, and drop the ones already fixed. Order the rest after the threads: `important`, then `pre_existing`, then `nit`.

If no candidates remain, stop. List the open threads you skipped, by state and with links, or report "No unresolved review comments to address" if there are none.

## Phase A - Triage (no code changes)

### a. Sort every candidate

Read the current code each candidate is about, and check the reviewer's claim against it. A candidate is **clear** only when all of these hold:

- The reviewer's claim is correct for the current code.
- There is one sensible fix. A choice that the repo's docs or the user's answer on the thread already settles counts as one.
- The fix is small, and stays within both what the thread asks for and what the PR is about.
- The fix cannot change computed results, the CLI, a file format, a public API, or anything else the project's users see.
- If the fix needs a test, the test goes at a seam that the existing tests already use.
- The thread has no fix marker, or the user has answered on it since the last one. A fix that the reviewer rejected goes to the user.
- The fix does not depend on another candidate that needs a decision.
- For a body finding, the review does not list it under a heading that says "needs a human".

Every other candidate **needs a decision**, including one where reviewers disagree with each other. When in doubt, it needs a decision. The user's answer on a thread settles whatever it covers, so a thread whose answer approves a fix is clear even when that fix changes results.

If a pushed commit already fixes a thread that has no fix marker for that commit, plan only the marker reply for that commit.

Then print the whole picture:

```
Found {N} unresolved threads and {M} body findings on {PR/MR ref}:

Will fix ({count}):
1. `{path}:{line}` - @{reviewer}: "{first ~80 chars}…" → {short plan}

Needs your decision ({count}):
2. `{path}:{line}` - @{reviewer}: "{first ~80 chars}…" → {why it isn't clear}
```

For a body finding, print its severity in place of the reviewer.

In an unattended run, write the question for each thread that needs a decision, record it as a `question`, and go to step d. In an attended run, take those candidates through steps b and c **one at a time**, in order. Discuss the `nit` body findings together as one batch, with a recommendation for each.

### b. Show the context and a suggestion

- Show the current file path and line number, or the original location if the issue cannot be located.
- Show the relevant code as it is now, or explain what moved or disappeared.
- Show the original comment, any fix replies, and the latest actionable follow-up in context.
- Explain what the reviewer is asking for.
- Suggest a concrete approach: what code to change and how, and for a change to observable behaviour, the seam its test goes at. If there are multiple reasonable approaches, describe the alternatives briefly.
- If the ask is ambiguous or you'd contest it, say so and suggest what you'd ask the reviewer.

### c. Ask the user what to do

Get an explicit decision using the active harness's structured question tool when available in the current mode (for example, `AskUserQuestion` in Claude Code, `request_user_input` in Codex, or `ask_user_question` in Pi). Otherwise ask in plain text and wait for the answer. If the caller cannot answer in this run, stop with the proposed decision instead of acting.

Present these options:

- **Apply**: Apply your suggestion as described.
- **Skip**: The user will handle it manually; leave the thread completely untouched (no code change, no reply). Don't re-ask about it later in this same run.
- **Reply to reviewer**: Draft a reply beginning with `Clarification requested:` and stating the question instead of changing code. The user approves the exact text.

Put your recommended option first and append `(Recommended)` to its label. This may be **Reply to reviewer** rather than **Apply** when the request is ambiguous or contested.

A body finding has no thread, so offer only **Apply** and **Skip** for it. Recommend **Skip** for a `pre_existing` bug whose fix would widen the PR, and suggest a separate issue.

The user provides a modified approach through the tool's automatic custom-answer path. Do not add `Modify approach`, `Other`, `Type something.`, or an equivalent option yourself when the structured tool supplies that path automatically.

### d. Record the plan

Store a plan entry per thread or body finding, clear ones included - enough to execute without re-deciding:

- `thread_id`, `path`, `line`, the first comment's reply target (see [REVIEW-THREADS.md](REVIEW-THREADS.md)), `reviewer_login`, and the comment ID and text of the request the plan covers. For a body finding: `path`, `line`, the finding's text, and the review's URL
- `action`: one of `change`, `skip`, `reply`, `question`
- `plan`: the change description with the seam its test goes at, the pushed commit that already has the fix, or the exact reply or question text

Phase A is done when every candidate has a plan entry. Go straight on to Phase B, without a second confirmation.

## Phase B - Execute

Before implementing, check that the published head and the threads still match the plan. If new commits or replies change the plan, take the affected threads through Phase A again before acting.

Process the `change` entries one at a time, in file order:

### a. Implement

Make exactly the change the plan calls for - nothing beyond that thread's scope. Don't bundle unrelated cleanup into the fix.

Build it with the method in the `implement` skill (`../implement/SKILL.md`, relative to this skill's folder). Read its Method and Rules while building sections. A fix that changes observable behaviour gets its failing test first, at the seam recorded in the plan, which counts as confirmed. The thread is the slice, and the commit below is its save point.

### b. Commit

One commit per thread or body finding. Follow this repo's/user's commit conventions, and format before committing with whatever this repo uses. The commit message should describe the change itself, not reference "PR comment #N" (that association lives in the reply, not the commit).

If a single commit incidentally also resolves another open candidate (common when two reviewers flag the same code), that's fine - reply to both threads with the same commit link in step d rather than making a redundant commit. Track `thread_id → commit_sha`.

If a change turns out to need a decision after all, or the tests won't pass within the planned change, restore the code to the previous commit. The thread now **needs a decision**: ask the user in an attended run, or change its entry to a `question` in an unattended one.

### c. Push

Once all `change` commits are made, push the branch (regular push only - never force-push; if the remote has moved, rebase and push again, and if it still fails, stop and tell the user). Push **before** replying so the commit links in step d actually resolve. If rebasing rewrites a commit, update the thread-to-commit mapping to the pushed SHA.

### d. Reply with the resolving commit link

Body findings get no reply; the next review checks the pushed code. For threads, re-fetch each one before posting. If it was resolved or a new or edited actionable request changes what the plan covered, withhold the marker and report the pushed commit and changed thread. Otherwise reply **on that specific thread** (not a general PR comment) with a short message linking the commit:

> Addressed in <commit link>.

Get the exact reply mechanics and commit-link format for the host platform from [REVIEW-THREADS.md](REVIEW-THREADS.md). Post only for pushed commits. If posting fails, check the thread before retrying. Report any missing reply with its pushed SHA so it can be retried without making another fix commit.

### e. Post the replies

For each `reply` and `question` thread, re-fetch it and post only if the thread is still open and no later message answers the question, posts the same question, or changes the request it refers to. On a failed write, check whether it landed before retrying.

- **`reply`**: Post the clarification text that the user approved.
- **`question`**: Post a reply that begins with `Decision needed:`. The user reads it on GitHub or GitLab without the rest of this run, so state the problem, the options, and the one you recommend, in a few plain sentences.

## Wrap up

Summarize:

- **Addressed**: Each thread or body finding with its commit link
- **Replied to reviewer**: Each thread with the gist of the reply
- **Waiting for you**: Every thread with an unanswered `Decision needed:` question, from this run or an earlier one, with its link and the question in one sentence. In an unattended run, also each body finding that needs a decision
- **Skipped**: Threads and body findings left untouched at the user's direction. Say that an unattended run will pick them up again unless the user replies on the thread. A body finding has no thread, so it comes back until a review drops it

Do **not** resolve/close any thread - that's the reviewer's call.

Park the slot with `wt.sh park` whenever you stop working in it, including when the run ends early or the user abandons it.
