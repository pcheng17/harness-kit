# Skills reach each other by path

Supersedes [ADR 0002](0002-harness-neutral-skill-invocation.md) and amends [ADR 0003](0003-playbooks-compose-skills-by-path.md).

A skill reaches another only by naming its `SKILL.md` by path relative to its own folder, whether the target is user-invoked or model-invoked: Read the `grilling` skill (`../grilling/SKILL.md`, relative to this skill's folder). ADR 0003's path form now governs every skill, not just playbooks. The "Load the skill (on Claude Code, call the Skill tool ...)" wording is retired, so no skill tells the agent to go through the Skill tool. A skill that needs one the user must drive as its own session still tells the user to run it (`/setup-pcheng-skills`). Which skills stay model-invoked is a separate decision, left open.

## Considered Options

- **Keep ADR 0002's Skill-tool wording for model-invoked targets**: rejected; it teaches the agent to reach skills through the Skill tool, and breaks if the target later becomes user-invoked.
- **Also make every skill user-invoked**: deferred; that removes automatic selection entirely and needs a skill-by-skill call.

## Consequences

- Every skill is coupled to the sibling install layout ADR 0002 avoided. Harness Kit links every skill directory into one skills directory per harness, so `../<name>/SKILL.md` resolves.
- A model-invoked skill can still fire on its own from its description; this ADR only governs how one skill reaches another.
