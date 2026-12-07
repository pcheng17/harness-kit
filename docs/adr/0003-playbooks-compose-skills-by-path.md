# Playbooks compose skills by path

A playbook is a user-invoked skill (`disable-model-invocation: true`, plus `agents/openai.yaml` for Codex) that sequences other skills and owns the lifecycle around them: worktree, review loop, PR. Each skill it sequences owns its own method and stays invocable alone. A playbook names every skill it composes by path relative to its own folder, e.g. Follow the `implement` skill (`../implement/SKILL.md`), whether that skill is user-invoked or model-invoked. We chose paths because the skills worth composing (`implement`, `address-pr-comments`) are user-invoked to keep them out of automatic selection, and Claude Code's Skill tool cannot load a user-invoked skill; one uniform form also keeps a playbook working when a composed skill's invocation mode changes. The user picks a playbook explicitly: there is no dispatcher skill, and no playbook starts another.

This amends ADR 0002. Its "Load the skill" wording still governs a non-playbook skill loading a model-invoked skill. Its rule that a user-invoked skill is never loaded by another skill narrows to: never through the Skill tool. Any skill may read a user-invoked skill's `SKILL.md` by path when it needs that method inline, and still tells the user to run one that must be its own session (`/setup-pcheng-skills`).

## Considered Options

- **Make composed skills model-invoked**: rejected; their descriptions would sit in context every turn and `implement` could fire on any coding request.
- **A central dispatcher (pstack's `poteto-mode`)**: rejected for now; the human chooses the playbook and controls each transition between planning, implementation, review, and shipping.
- **Playbooks as plain Markdown under a router skill**: rejected; each playbook needs its own invocation name.

## Consequences

- Sibling paths couple playbooks to the install layout ADR 0002 avoided. Harness Kit links every skill directory into one skills directory per harness, so `../<name>/SKILL.md` resolves; a skill installed without its siblings breaks its playbooks.
- Every loop in a playbook carries a numeric budget and a named stop, and no playbook merges.
