# Playbooks compose skills by path

Amended by [ADR 0004](0004-every-skill-reference-uses-a-path.md): every skill, not only a playbook, names the skills it reaches by path.

A playbook is a user-invoked skill (`disable-model-invocation: true`, plus `agents/openai.yaml` for Codex) that sequences other skills and owns the lifecycle around them: the worktree, the review loop, and the PR. Each skill it sequences owns its own method and stays invocable alone. A playbook names every skill it composes by path relative to its own folder, whether that skill is user-invoked or model-invoked. For example: Follow the `implement` skill (`../implement/SKILL.md`). We chose paths because `implement` and `address-pr-comments` are user-invoked to keep them out of automatic selection, and Claude Code's Skill tool cannot load a user-invoked skill. One form for every skill also keeps a playbook working when a composed skill's invocation mode changes. The user picks a playbook explicitly. There is no dispatcher skill, and no playbook starts another.

This amends ADR 0002. Its "Load the skill" wording still governs a non-playbook skill loading a model-invoked skill. Its rule that a user-invoked skill is never loaded by another skill now means never through the Skill tool. Any skill may read a user-invoked skill's `SKILL.md` by path when it needs that method inline, and still tells the user to run one that must be its own session (`/setup-pcheng-skills`).

## Considered Options

- **Make composed skills model-invoked**: rejected; the agent would load their descriptions into context every turn, and `implement` could fire on any coding request.
- **A central dispatcher (pstack's `poteto-mode`)**: rejected for now; the human chooses the playbook and controls each transition between planning, implementation, review, and shipping.
- **Playbooks as plain Markdown under a router skill**: rejected; each playbook needs its own invocation name.

## Consequences

- Sibling paths couple playbooks to the install layout ADR 0002 avoided. Harness Kit links every skill directory into one skills directory per harness, so `../<name>/SKILL.md` resolves. A playbook installed without the skills it composes cannot run.
- Every loop in a playbook has a numeric budget and a named stop, and no playbook merges.
