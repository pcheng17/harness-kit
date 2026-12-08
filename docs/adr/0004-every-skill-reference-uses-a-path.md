# Every skill reference uses a path

Supersedes [ADR 0002](0002-harness-neutral-skill-invocation.md). Amends [ADR 0003](0003-playbooks-compose-skills-by-path.md).

A skill that needs another skill names it by path, relative to its own folder: Read the `grilling` skill (`../grilling/SKILL.md`, relative to this skill's folder). This holds for every skill, user-invoked or model-invoked, playbook or not. Invocation now decides only whether the agent can discover a skill on its own. It no longer decides whether another skill can reach it.

ADR 0002 told a skill to load a model-invoked skill with the Skill tool on Claude Code and to read its `SKILL.md` elsewhere. ADR 0003 then required paths in playbooks and for any user-invoked skill, because the Skill tool refuses a user-invoked skill. That left two forms, and an author had to check a skill's invocation mode before referencing it. A change of mode broke references written in the ADR 0002 form.

ADR 0002 rejected paths for two reasons. ADR 0003 already accepted the first, the coupling to the install layout. The second, skipping Claude Code's tool-based loading, costs nothing here: no skill uses `allowed-tools`, `context: fork`, `$ARGUMENTS`, or `` !`cmd` `` expansion, the features only that loading applies.

We tested whether a skill read by path survives compaction worse than one loaded through the Skill tool. On Claude Code 2.1.339, after `/compact`, the harness restored the file read by path word for word as a recently read file. It did not restore the skill loaded through the Skill tool. That skill survived only where the summary happened to quote it. Path loading held up at least as well. Restoration of read files is likely limited to recent reads, so a long playbook can still lose a composed skill.

## Considered options

- **Keep both forms**: rejected. Every reference depends on the target's invocation mode.
- **Render each harness's wording at build time**: rejected. The path form already works on every harness, so the adapter would add machinery for no gain.

## Consequences

- `tests/test_skill_references.py` fails on a "the `x` skill" mention in `content/skills` that lacks `../x/SKILL.md` on the same line, on a path that does not resolve, and on any mention of the Skill tool. A `/name` label for a command the user types stays allowed.
- A skill that other skills reach keeps out the features that only tool-based loading applies.
- A playbook tells the agent to re-read itself and the current step's composed `SKILL.md` after compaction. A playbook started with a slash command loads through the Skill tool, so compaction can drop that instruction along with the rest of the playbook. It then holds only if the summary keeps it.
