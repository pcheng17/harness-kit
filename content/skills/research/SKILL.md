---
name: research
description: "Research a question against primary sources in a background agent, and save the cited findings as a Markdown file in the repo."
disable-model-invocation: true
---

Spin up a **background agent** with a fresh context window to do the research, so you keep working while it reads.

Its job:

1. Investigate the question against **primary sources** - official docs, source code, specs, first-party APIs - not a secondary write-up of them. Follow every claim back to the source that owns it.
2. Write the findings to a single Markdown file, citing each claim's source, and edit it with the `technical-writing` skill. Give the agent that skill's absolute path, resolved from `../technical-writing/SKILL.md` relative to this skill's folder.
3. Save it where the repo already keeps such notes; match the existing convention, and if there is none, put it somewhere sensible and say where.
