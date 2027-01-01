# Issue tracker: Linear

Specs and tickets for this repo live as Linear issues.

## Connect to Linear

Use the Linear MCP server for tracker operations. Discover the available tools and their input schemas in the current session. If the server reports that authorization is required, follow the connection flow provided by the current harness. If the tools remain unavailable, tell the user what access is missing.

## Team scoping

Linear issues live under a specific **team** (and optionally a **project**) within the workspace, not just "the repo." `/setup-pcheng-skills` resolves this once, at setup time, and records it below - skills should read it from here rather than asking the user each time.

**Team:** _(filled in by `/setup-pcheng-skills`)_
**Project:** _(optional - filled in by `/setup-pcheng-skills` if the user scopes to one)_

## Conventions

- **Identifiers**: Use the full issue key, such as `ENG-123`, when referencing an issue. If a tool requires an internal ID, search by the full key and verify the exact match before using its ID.
- **Create an issue**: Provide the configured team, the project if scoped to one, the title, and the description. Resolve the team or project to an ID if the tool requires it.
- **List issues**: Filter by team, state, and label as needed.
- **Comment on an issue**: Use the Linear comment operation with the issue reference its schema requires.
- **Labels vs. state**: Linear separates **workflow state** (e.g. Backlog, Todo, In Progress, Done, Canceled - one per issue) from **labels** (free-form tags, many per issue). Triage roles map to **labels** here (see `triage-labels.md`), independent of whatever workflow state the issue is in.
- **Starting work**: When beginning work on a Linear ticket, transition its state to **In Progress** via the MCP update-issue tool.
- **Triage label removal**: Whenever a ticket's state is transitioned to In Progress, remove its triage label (see `triage-labels.md`) as part of that same update, if one is present on the ticket.
- **Opening a PR**: Include the Linear ticket's URL and key in the PR description, so GitHub and Linear can connect the PR to the ticket.
- **Close**: Setting an issue's state to a terminal state (e.g. Done/Canceled) via the MCP update-issue tool - there is no separate "close" action.

## Pull/merge requests as a triage surface

Not applicable. Linear is issue-only - it doesn't host code or pull requests. If this repo's PRs/MRs live on GitHub or GitLab, configure that surface separately in `docs/agents/issue-tracker.md` (Linear can still be the source of truth for issues while PRs are triaged on the git host).

## When a skill says "publish to the issue tracker"

Create a Linear issue in the configured team and project.

## When a skill says "fetch the relevant ticket"

Read the issue using its full key or resolved internal ID. Fetch its comments as well. If the issue result does not include comments, use the available comment retrieval operation with the issue reference its schema requires.

An agent brief comment (from the `triage` skill) is the contract: where it and the issue body disagree, the newest brief wins.
