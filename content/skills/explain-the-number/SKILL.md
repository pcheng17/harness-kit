---
name: explain-the-number
description: Check a measured number before trusting it. Use before running a benchmark, profile, or eval, and before reporting or acting on a speedup, regression, latency, throughput, or eval score.
metadata:
  credits:
    skill: principle-explain-the-number
    author: Lauren Tan
    organisation: Cursor
    license: MIT
    url: "https://github.com/cursor/plugins/blob/main/pstack/skills/principle-explain-the-number/SKILL.md"
---

# Explain the Number

A number earns trust once you know what limits it and have ruled out that it measured something other than the work you think.

1. **Before you run**: Write down the decision the number feeds and the result that would change it. Repeat the baseline to measure the noise floor.
2. **Find the limiter** (performance numbers): Ask "why not twice as fast?" and name the resource or code path that bounds the result, from a profile or counters taken during the run. A limiter guessed from reading the code is a hypothesis until a profile confirms it.
3. **Rule out the impostors**: List what else the number could be measuring (errors or early exits, skipped or cached work, code that never ran, a debug build, an untuned baseline, warm-up, a workload too small to matter) and rule out each with evidence, such as the correctness check passing on the measured run or the count of operations performed. For an eval score, also confirm that every run attempted the task, that the gap holds across trials and models, and that the scenario matters to the decision from step 1.
4. **Report the number with its context**: When the run-to-run spread is larger than the effect, report the effect as noise. Otherwise report the run count, the spread, the limiter for a performance number, the evidence against each impostor, and the command that produced the number.

Done when the report carries every item in step 4.
