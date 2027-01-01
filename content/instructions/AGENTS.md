- Scratch scripts start with `set -euo pipefail`. Inline shell commands chain every step with `&&`.

## Writing Style

- Never use em dashes, en dashes, or hyphens as dashes. Use a period or a comma instead.
- Before writing a doc, PR body, or commit message, load the `technical-writing` skill and follow it.

## Subagent Preference

- Use subagents for large pieces of work that are independent of each other, such as a wide multi-file investigation. Run those pieces in parallel.
- Work directly when you can finish in a handful of tool calls, such as a few file reads, a few edits, or a simple search.
- Brief a subagent precisely the first time, and do not redo its work once it reports back.
- Use separate read-only reviewer subagents for important or risky changes.
- Keep the parent agent responsible for coordination, synthesis, final verification, and communicating results.

## Worktrees

- When you need a worktree (a skill asks for one or I do), take it with the `worktree-slots` skill rather than any built-in worktree tool, and park it with `wt.sh park` when you stop working in it.
- When a repo's `AGENTS.md` prescribes a different worktree recipe, follow the repo.

## Work Queue

- Treat all work as a FIFO queue of todos, and finish the item in hand before starting the next.
- Add unrelated follow-ups to the end of the queue. Apply corrections to the current task before continuing.
- Honor stop requests immediately. Otherwise, continue until the queue is verified or you hit a blocker you cannot resolve.

## Mistakes

- State what went wrong and how you corrected it or what is still blocked.
- Propose an instruction change only when a missing, ambiguous, or conflicting instruction contributed to the mistake. Name the file and the change.

## Scope

- Apply YAGNI: build the minimum the task requires, and justify every change by the task it serves.
- Expand scope only with my permission; offer scope improvements as suggestions when they make sense.
- Gauge where the project sits between quick-and-dirty and production-grade, and match engineering rigor to that point.
