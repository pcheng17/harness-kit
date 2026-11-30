---
name: address-pr-comments
description: "Discuss new and follow-up PR review comments, then commit agreed fixes and reply on their threads."
disable-model-invocation: true
---

# Address PR Comments

Work through a pull/merge request's unresolved review threads in **two phases**:

1. **Discuss** - scan *every* unresolved thread, then walk them one at a time. For each, show the context, offer an analysis and a concrete suggestion, and get the user's decision. **No code is touched in this phase.**
2. **Execute** - carry out the agreed plan: one commit per thread, push, then reply on each thread with a link to the commit that resolved it.

The commit reply is the handoff to `code-review`: it identifies a fix awaiting verification, not a closed thread. This skill leaves resolution to the reviewer.

## Reference doc

[REVIEW-THREADS.md](REVIEW-THREADS.md) - exact fetch/reply mechanics per platform (GitHub, GitLab, Linear diffs). Read it before touching any platform API; don't guess at endpoints.

## 0. Figure out where the code review lives

Code review threads live wherever the PR/MR itself lives, which is not always the same place as the issue tracker (e.g. issues in Linear, code on GitHub). Resolve the host in this order:

1. If `docs/agents/issue-tracker.md` exists (written by `/setup-pcheng-skills`) and names GitHub or GitLab, use that.
2. If it names Linear, look up the exact PR/MR in Linear's diff-review tools. Use Linear only if the result matches the selected PR/MR's code host, project, and number. If you must identify the PR/MR first, use the code host in step 3 for that lookup. Otherwise fall back to the code host for review threads.
3. Infer from `git remote -v` (`github.com` → GitHub, `gitlab.com` or a self-hosted GitLab host → GitLab).
4. If still unclear, ask the user.

## 1. Identify the PR/MR

If the user didn't name one, default to the PR/MR associated with the current branch. Confirm before proceeding if there's any doubt which one they mean. Carry its host, project, and number into every thread lookup.

Do all work in a separate worktree on the PR/MR's branch. Unless the repo prescribes its own recipe, load the `worktree-slots` skill (on Claude Code, call the Skill tool with "worktree-slots"; elsewhere, read its `SKILL.md`), take the worktree with its `scripts/wt.sh take <branch>` and `cd` to the path it prints last. Pull the latest. **Stop** if there are uncommitted changes (`git status --porcelain` is non-empty) and ask the user to commit or stash before continuing.

## 2. Fetch every thread and filter to candidates

On every run, fetch all review threads with their full comment history and resolution state (see [REVIEW-THREADS.md](REVIEW-THREADS.md)). Classify each thread from its history, oldest comment first:

1. **Resolved** on the platform: skip.
2. **Awaiting verification**: a fix marker follows the latest actionable reviewer request, with no later reply that asks for more work or requests evidence needed to verify the fix. Skip until that happens; acknowledgements do not reset this state.
3. **Awaiting clarification**: a `Clarification requested:` reply asks the reviewer a question they have not answered. Skip until the reviewer answers it or changes the request.
4. **Actionable**: an open thread has an unaddressed request, including a regression on a reopened thread or a request that can proceed after a clarification answer. Include it even when the anchor is outdated or its file moved or disappeared. Locate the issue in the current code; if you cannot, discuss whether to ask the reviewer for clarification.

Distinguish fix markers from reviewer requests by their content, not by login: both agents may use the same account. Skip threads that contain no actionable request. Order candidates **oldest first** (by the thread's first comment), and summarize the latest request on each. If none remain, report "No unresolved review comments to address" and stop.

## Phase A - Discuss (no code changes)

First, print a numbered summary so the user has the whole picture up front:

```
Found {N} unresolved threads on {PR/MR ref}:

1. `{path}:{line}` - @{reviewer}: "{first ~80 chars}…"
2. `{path}:{line}` - @{reviewer}: "{first ~80 chars}…"
…
```

Then go through each candidate **one at a time**, in order. For each:

### a. Show the full context

- The current file path and line number, or the original location if the issue cannot be located
- The relevant code as it is now, or an explanation of what moved or disappeared
- The original reviewer's comment, any fix replies, and the latest actionable follow-up in context

### b. Offer analysis and a suggestion

- Explain what the reviewer is asking for.
- Suggest a concrete approach - what code to change and how. If there are multiple reasonable approaches, describe the alternatives briefly.
- If the ask is ambiguous (an open question, a suggestion you'd contest, a nitpick with no obvious resolution, or anything with more than one reasonable interpretation), say so and suggest what you'd ask the reviewer.

### c. Ask the user what to do

Use the harness's structured question tool (`ask_user_question` in Pi or `AskUserQuestion` in Claude Code, for example) to get an explicit decision. Do not use a plain-text prompt when a structured question tool is available. Only fall back to a plain prompt in a non-interactive environment or a harness without such a tool.

Present these options:

- **Apply** - apply your suggestion as described.
- **Skip** - the user will handle it manually; leave the thread completely untouched (no code change, no reply). Don't re-ask about it later in this same run.
- **Reply to reviewer** - draft a reply beginning with `Clarification requested:` and stating the question instead of changing code. The user approves the exact text.

Put your recommended option first and append `(Recommended)` to its label. This may be **Reply to reviewer** rather than **Apply** when the request is ambiguous or contested.

The user provides a modified approach through the tool's automatic custom-answer path. Do not add `Modify approach`, `Other`, `Type something.`, or an equivalent option yourself when the structured tool supplies that path automatically.

### d. Record the decision

Store a plan entry per thread - enough to execute without re-deciding:

- `thread_id`, `path`, `line`, the first comment's reply target (see [REVIEW-THREADS.md](REVIEW-THREADS.md)), `reviewer_login`, and the approved request's comment ID and text
- `action`: one of `change`, `skip`, `reply`
- `plan`: the agreed change description, or the exact reply text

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

Process the `change` threads one at a time, in file order:

### a. Implement

Make exactly the change the plan calls for - nothing beyond that thread's scope. Don't bundle unrelated cleanup into the fix.

### b. Commit

One commit per thread. Follow this repo's/user's commit conventions, and format before committing (e.g. `git rbx format` in Roblox repos, or whatever this repo uses). The commit message should describe the change itself, not reference "PR comment #N" (that association lives in the reply, not the commit).

If a single commit incidentally also resolves another open candidate (common when two reviewers flag the same code), that's fine - reply to both threads with the same commit link in step d rather than making a redundant commit. Track `thread_id → commit_sha`.

If a change turns out to be unclear or the file has diverged from what the plan assumed, **stop and ask the user** - don't silently skip or guess.

### c. Push

Once all `change` commits are made, push the branch (regular push only - never force-push; if the remote has moved, rebase and push again, and if it still fails, stop and tell the user). Push **before** replying so the commit links in step d actually resolve. If rebasing rewrites a commit, update the thread-to-commit mapping to the pushed SHA.

### d. Reply with the resolving commit link

Re-fetch each thread before posting. If it was resolved or a new or edited actionable request changes what the approval covered, withhold the marker and report the pushed commit and changed thread. Otherwise reply **on that specific thread** (not a general PR comment) with a short message linking the commit:

> Addressed in <commit link>.

Get the exact reply mechanics and commit-link format for the host platform from [REVIEW-THREADS.md](REVIEW-THREADS.md). Post only for pushed commits. If posting fails, check the thread before retrying. Report any missing reply with its pushed SHA so it can be retried without making another fix commit.

### e. Send the clarification replies

For each `reply` thread, re-fetch it and post the user-approved clarification only if the thread is still open and no later message answers the question, posts the same question, or changes the request it refers to. On a failed write, check whether it landed before retrying.

## Wrap up

Summarize:

- **Addressed** - each thread with its commit link
- **Replied to reviewer** - each thread with the gist of the reply
- **Skipped** - threads left untouched at the user's direction

Do **not** resolve/close any thread - that's the reviewer's call.

Park the slot with `wt.sh park` whenever you stop working in it, including when the run ends early or the user abandons it.
