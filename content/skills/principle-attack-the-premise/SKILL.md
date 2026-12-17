---
name: principle-attack-the-premise
description: "Test the premise behind repeated failed fixes before writing another."
disable-model-invocation: true
metadata:
  credits:
    skill: principle-attack-the-premise
    author: Lauren Tan
    organisation: Cursor
    license: MIT
    url: "https://github.com/cursor/plugins/blob/main/pstack/skills/principle-attack-the-premise/SKILL.md"
---

# Attack the Premise

When two fixes have failed the same **check** (a test, a build, a benchmark, a CI job), suspect the **premise** they share before the fixes themselves. The premise is the one sentence every failed fix assumed.

1. Write the premise down.
2. Name an observation that would come out differently if the premise were false. Make the observation by running a command, reading a value, or printing state. Look at how the failures are distributed (which inputs, runs, or platforms fail) as well as how large they are.
3. Once the observation is in, act on it. If it supports the premise, go back to fixing. If it contradicts the premise, find what the failures share that the premise didn't predict, and fix that. When one part always lands on the failing side, change what puts it there instead of adding a mechanism that cleans up after it.

Report the premise and the observation with the fix.
