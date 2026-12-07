# Skill mechanics

The skill-specific branch of [`writing-for-agents`](SKILL.md): what changes when the document is a skill (frontmatter, the invocation choice, reaching other skills, and router skills). Everything else about writing it is the universal reference in `SKILL.md`.

## Invocation

Two choices, trading the two loads:

- A **model-invoked** skill keeps a `description`, so the agent can fire it autonomously, and other skills can reach it. You can still type its name: model-invocation always _includes_ user reach; a description only ever adds agent discovery, never removes the human's. The description is the skill's top-level context pointer, forced to stay loaded at all times: permanent context load in exchange for discoverability. A model-invoked skill whose content is all reference is also one home for shared reference: another skill can invoke it, so reference needed by several skills lives in one place. Mechanics: omit `disable-model-invocation`, and write a model-facing description carrying the trigger branches (the pointer-writing rules in `SKILL.md` apply in full).
- A **user-invoked** skill strips the description from the agent's reach: on harnesses that honor the flag (see below), only the human typing its name can invoke it; another skill reaches it only by reading its `SKILL.md` by path (see Playbooks). Zero context load, but it spends cognitive load: you are the index that must remember it exists. Mechanics: set `disable-model-invocation: true`; the `description` becomes human-facing: a one-line summary, trigger lists stripped.

The `disable-model-invocation` field is harness-specific. Claude Code and Pi both honor it (Pi still runs the skill when the user types `/skill:name`). Codex ignores that frontmatter field and uses a per-skill `agents/openai.yaml` instead. For a user-invoked skill, keep `disable-model-invocation: true` in `SKILL.md` and add:

```yaml
policy:
  allow_implicit_invocation: false
```

This disables implicit invocation in Codex while retaining explicit `$skill-name` invocation. Model-invoked skills can omit the file because `allow_implicit_invocation` defaults to `true`. Harness Kit links each whole skill directory, including this metadata.

Pick model-invocation only when the agent must reach the skill on its own, or another skill must. If it only ever fires by hand, make it user-invoked and pay no context load.

Shared reference several skills need can live in one skill, whatever its invocation mode: the others read it by path (see Reaching another skill).

## Reaching another skill

When a step needs another skill, name its `SKILL.md` by path, relative to the skill's own folder, whatever the target's invocation mode: Read the `grilling` skill (`../grilling/SKILL.md`, relative to this skill's folder). Don't name the Skill tool, `/grilling`, or "run the `grilling` skill": the agent should read a skill because a step points at its file, not choose one on its own. Harness Kit links skill directories as siblings, so `../<name>/SKILL.md` resolves on every harness. A step needing two skills names both paths. (Recorded as ADR 0004 in harness-kit.)

When a step needs a skill the user must drive as its own session, tell the user to run it: "If not, tell the user to run `/setup-pcheng-skills`." Router prose that names skills for the human to pick from isn't invoking anything, so it keeps `/name` labels.

Ask for a sub-agent as "spawn a sub-agent with a fresh context window", not by a harness's tool name (`Agent`, `spawn_agent`). Some harnesses (Codex, for one) fork the parent conversation by default, and a fork inherits the context the sub-agent was meant to escape.

## Playbooks

A **playbook** is a user-invoked skill that sequences other skills and owns the lifecycle around them: the worktree, the review loop, and the PR. Each skill it sequences owns its own method and stays usable alone. Like any skill, a playbook names every skill it composes by path: Follow the `implement` skill (`../implement/SKILL.md`). Give each loop in a playbook a numeric budget and a named stop. (Recorded as ADR 0003 in harness-kit.)

## Splitting by invocation

The invocation cut of splitting (the sequence cut lives in `SKILL.md`): split off a model-invoked skill when you have a distinct leading word that should trigger it on its own (a trigger word you actually use in your prompts), or another skill must reach it. You pay context load for the new always-loaded description, so that independent reach has to be worth it.

## Router skills

When user-invoked skills multiply past what you can remember, that piled-up cognitive load is cured by a **router skill**: one user-invoked skill that names the others and when to reach for each, so the human has one skill to remember instead of many. It names commands for the human to invoke; each skill's invocation metadata keeps it out of automatic selection.
