# Load model-invoked skills without a per-harness aside

Amends [ADR 0002](0002-harness-neutral-skill-invocation.md).

When a skill's step needs a model-invoked skill, the instruction says only: Load the `grilling` skill. A step needing two says: Load the `grilling` and `domain-modeling` skills. The verb "Load" starts the instruction, after any condition such as "If the request needs fleshing out".

ADR 0002 added an aside to each load: "(on Claude Code, call the Skill tool with "grilling"; elsewhere, read its `SKILL.md`)". The aside repeats what each harness already tells the model:

- **Claude Code**: It gives the model its list of model-invoked skills, and the Skill tool's instructions say to call it when a listed skill fits.
- **Pi**: It lists each skill's `SKILL.md` path and tells the model to read the file. A Pi session confirmed that Pi does not need the aside.
- **Codex**: Its built-in instructions (0.157.0, quoted in ADR 0002) say that filesystem skills "should be read from the filesystem", and it lists each skill's path.

Upstream (mattpocock/skills #878) found that naming the Skill tool loads more reliably than `/x` prose. That comparison did not test an explicit "Load" instruction that names a listed skill, which is the form this ADR keeps. Observation on Claude Code supports the form: the global instructions say only "take it with the `worktree-slots` skill", which is weaker than a "Load" instruction, and sessions still load it through the Skill tool.

A passing mention such as "edit it with the `x` skill", the phrase "run the `x` skill", and `/x` prose stay rejected. A step that uses a skill leads with the load: Load the `technical-writing` skill and edit the body with it. A step that hands a skill to a sub-agent gives the sub-agent the skill's absolute `SKILL.md` path, because the sub-agent reads that path on every harness.

## Considered Options

- **Keep the aside**: Rejected. It costs about 13 words a reference and repeats each harness's own loading instructions.
- **Keep only the Claude Code half**: Rejected for now. No observed Claude Code session skipped a "Load" instruction. If one does, restore "call the Skill tool with "x"" for that reference.

## Consequences

- Each load is one short instruction that reads the same on every harness.
- The evidence is observation, not a controlled test. A skipped load on any harness reopens this decision.
