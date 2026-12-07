---
name: code-review
description: Review the changes since a fixed point (commit, branch, tag, merge-base, or PR) along three axes - Standards (does the code follow this repo's documented coding standards?), Spec (does the code match what the originating ticket/spec asked for?), and Correctness (does the code work?). Runs each axis in a parallel sub-agent, verifies the findings, and reports the axes side by side. Use for a branch, work-in-progress changes, "review since X", or a PR review or re-review. Reports by default; publishes thread updates when explicitly invoked for a named PR/MR or asked to publish.
---

Three-axis review of the diff between the working state and a fixed point:

- **Standards**: Does the code conform to this repo's documented coding standards?
- **Spec**: Does the code faithfully implement the originating ticket / spec?
- **Correctness**: Does the code work, with no bugs, unhandled failures, or security holes?

Each axis runs as a **parallel sub-agent** so they don't pollute each other's context, a fresh verifier then tries to refute each axis's findings, and this skill aggregates what survives. Start every sub-agent, reviewers and verifiers alike, with a fresh context window rather than a fork of this conversation: a fork would hand it the author's account of the work. A repo can add a **verification gate** (build, tests, coverage) through its review addendum; see step 3.

Your **caller** is whoever gave you this work: the user, or the agent that briefed you. If you can't ask them mid-task, end your turn with the question.

Use PR/MR thread history to verify past fixes, follow up on work still needed, and identify distinct new findings. Publish thread updates only if the caller explicitly invokes this skill for a named PR/MR or explicitly asks to publish updates on the selected PR/MR. A request for a review or opinion alone, including when the skill is model-selected or called by another agent, does not authorize publication. Report-only or read-only instructions override publication.

## Process

### 1. Pin the fixed point

Run `git fetch` first so remote refs are current, then resolve the fixed point from what your caller said:

- **A ref** (commit SHA, branch, tag, `main`, `HEAD~5`): Use it as given.
- **A PR/MR** (number or link): Look up its base branch, head branch, published head SHA, and body (`gh pr view <n> --json baseRefName,headRefName,headRefOid,body` on GitHub). The fixed point is `origin/<base>`.
- **Nothing**: Use the current branch's open PR/MR to find the base, if any; otherwise use the remote default branch (`git symbolic-ref --short refs/remotes/origin/HEAD`). Treat an inferred PR/MR as report-only unless the caller explicitly asks to publish. State the choice in the report.

Then choose the review target and diff:

- **Published PR/MR**: Use `git diff <fixed-point>...<published-head-sha>`. Reviewers and verifiers must read files and run checks from a clean checkout of that exact SHA, even in report-only mode. An inferred PR/MR with differing local work falls back to a local review, with no proposed or published thread dispositions. Otherwise, unless the current checkout is already clean at that SHA, review in a separate worktree so local work stays undisturbed. Unless the repo prescribes its own recipe, use the `worktree-slots` skill (`../worktree-slots/SKILL.md`, relative to this skill's folder). Fetch the head (`git fetch origin pull/<number>/head` on GitHub, `merge-requests/<number>/head` on GitLab), then run `../worktree-slots/scripts/wt.sh take --detach <published-head-sha>` and `cd` to the path it prints last. If that SHA cannot be fetched, stop. The worktree is then the **reviewed checkout**.
- **Local, clean tree**: Use `git diff <fixed-point>...HEAD`.
- **Local, dirty tree**: Use `git diff $(git merge-base <fixed-point> HEAD)`, which adds staged and unstaged changes to the committed ones. List untracked files with `git ls-files --others --exclude-standard` beside the diff command so reviewers read them whole. Note in the report that uncommitted work was included.

Note the commits with `git log <fixed-point>..<published-head-sha> --oneline` for a published PR/MR and `git log <fixed-point>..HEAD --oneline` for a local review.

Before going further, confirm the fixed point resolves (`git rev-parse <fixed-point>`). An empty diff (including untracked files) stops a local review. On a PR/MR, still check existing threads: a change may have been removed entirely.

Set the **word cap** from the diff's size (`--shortstat` on the chosen diff command): 400 words per reviewer, 800 when insertions plus deletions exceed 1,000.

### 2. Identify the spec source

Look for the originating spec, in this order:

1. Issue references in the commit messages or PR body (`#123`, `Closes #45`, GitLab `!67`, Linear `ENG-123`, etc.) - fetch via the workflow in `docs/agents/issue-tracker.md`. If that file is missing, tell your caller that the user needs to run `/setup-pcheng-skills`, and carry on down this list.
2. A path your caller passed as an argument.
3. A spec file under `docs/`, `specs/`, or `.scratch/` matching the branch name or feature.
4. If nothing is found, ask your caller where the spec is. If they say there isn't one, the **Spec** sub-agent will skip and report "no spec available".

When step 1 selected a published PR/MR as the review target, fetch every review thread with its full history, resolved state, and anchor state. Use the shared [review-thread reference](../address-pr-comments/REVIEW-THREADS.md) to choose the review surface and fetch threads. Do this on the first review and every re-review; thread history is the source of truth for outstanding issues.

**Choose the review scope.** First reviews and explicit requests for a full re-review cover the full current diff. A PR/MR re-review otherwise covers open threads, changes to the reviewed diff, and any new evidence (for example, a failing check or reproducer). Read beyond that scope as needed to verify a fix or trace a regression. Use a supplied or retrievable review report or code-host record for the prior head and effective base (`git merge-base <fixed-point> <head>`). A thread anchor alone does not establish either. If a prior review is known but no reliable delta can be recovered, cover the full diff and apply the re-review publication threshold. If no prior review is known, treat it as a first review.

If both the head and effective base match the prior review, skip the general search. Check any open issues, unanswered author questions, and new evidence; if there are none, report that nothing needs re-review and stop. An explicit full re-review overrides these scope shortcuts, not the publication threshold in step 6.

### 3. Identify the standards sources

Search the repo for every file that documents how code should be written. When `CODING_STANDARDS.md` or `CONTRIBUTING.md` exists, it must be on the list.

If `docs/agents/code-review.md` exists, it is the repo's **review addendum**: per-repo input this skill cannot infer (architecture docs, language-specific lowered-bar moves, deterministic checks, build and test commands). Read it and apply each section it has:

- **Standards sources**: Add the listed files to the standards sources.
- **Lowered-bar patterns**: Append them to the lowered-bar check below.
- **Mechanical checks**: Run the listed command(s) now, before spawning anything, with the fixed point from step 1 as the argument. Paste every line of stdout into the Standards brief verbatim so the sub-agent reports it rather than re-deriving it. Lines are hard findings unless the addendum marks a class of them as judgement calls. If a command fails to run (a bad argument or missing tool, as opposed to reporting findings), stop and report that instead of reviewing.
- **Reviewer brief**: Append it to every reviewer brief. It says what this repo's maintainer weights most.
- **Verification**: Run in step 4 as an extra sub-agent.

A missing addendum is fine: the repo gets the generic review.

On top of whatever the repo documents, the Standards axis always carries the **smell baseline** below - a fixed set of Fowler code smells (_Refactoring_, ch.3) that applies even when a repo documents nothing. Two rules bind it:

- **The repo overrides**: A documented repo standard always wins; where it endorses something the baseline would flag, suppress the smell.
- **Always a judgement call**: Each smell is a labelled heuristic ("possible Feature Envy"), never a hard violation - and, like any standard here, skip anything tooling already enforces.

Each smell reads *what it is* → *how to fix*; match it against the diff:

- **Mysterious Name**: A function, variable, or type whose name doesn't reveal what it does or holds. → rename it; if no honest name comes, the design's murky.
- **Duplicated Code**: The same logic shape appears in more than one hunk or file in the change. → extract the shared shape, call it from both.
- **Feature Envy**: A method that reaches into another object's data more than its own. → move the method onto the data it envies.
- **Data Clumps**: The same few fields or params keep travelling together (a type wanting to be born). → bundle them into one type, pass that.
- **Primitive Obsession**: A primitive or string standing in for a domain concept that deserves its own type. → give the concept its own small type.
- **Repeated Switches**: The same `switch`/`if`-cascade on the same type recurs across the change. → replace with polymorphism, or one map both sites share.
- **Shotgun Surgery**: One logical change forces scattered edits across many files in the diff. → gather what changes together into one module.
- **Divergent Change**: One file or module is edited for several unrelated reasons. → split so each module changes for one reason.
- **Speculative Generality**: Abstraction, parameters, hooks, or flexibility added for needs the spec doesn't have: an option no caller sets, an interface with one implementation. → delete it; inline back until a real need shows.
- **Lazy Element**: A helper, class, or interface the change adds that doesn't earn its keep: it has one caller and reads no clearer than its inlined body. → inline it.
- **Message Chains**: Long `a.b().c().d()` navigation the caller shouldn't depend on. → hide the walk behind one method on the first object.
- **Middle Man**: A class, function, or layer that mostly just delegates onward: it fails the deletion test (delete it and no complexity reappears in its callers). → cut it, call the real target direct.
- **Refused Bequest**: A subclass or implementer that ignores or overrides most of what it inherits. → drop the inheritance, use composition.

The Standards axis also carries the **lowered-bar check**. An agent facing a red check tends to take the cheapest road to green, so flag each of these the diff introduces as a hard finding, even where tooling would otherwise catch it:

- **Threshold moved**: A coverage or performance budget lowered, a lint rule or severity relaxed, a check dropped from CI.
- **Test weakened**: `.skip`/`xfail` added, a test file deleted, assertions removed from a test that stayed.
- **Checker silenced**: A new suppression (`@ts-ignore`, `eslint-disable`, `# noqa`, `# type: ignore`, `istanbul ignore`, `nosemgrep`).
- **Work unfinished**: A stub that throws, an empty `catch`, a `TODO` where the implementation should be.

### 4. Spawn the sub-agents in parallel

Before spawning, save the full output of the diff command from step 1 with color disabled. Use a dedicated scratch directory outside the checkout (`mktemp -d "${TMPDIR:-/tmp}/review.XXXXXX"` or a harness-provided scratch directory shared with the children). Give each child the diff file's absolute path. If a child cannot read that path, give it the full saved diff as text instead.

Give each reviewer the diff command, the commit list, the untracked-file list, and its sources. For a scoped re-review, also give the last reviewed head if known, the changes and evidence selected in step 2, and the publication threshold from step 6. Treat the full saved diff as context on that pass, not an instruction to search unchanged work for optional improvements. Tell reviewers to read each untracked file in full and to read the full touched files and their callers wherever a finding depends on code outside the hunk. Never pass the author's account of the work: a reviewer handed conclusions tends to validate them.

Spawn every sub-agent (Standards, Spec, Correctness, and Verification when the addendum calls for it) in the same turn so they run concurrently, not one after the other. Use the reviewed checkout as their working directory.

Every reviewer brief also carries these shared rules:

- The **checkout rule**: "Read files and run checks only in `<reviewed checkout path>`." (Fill in its absolute path.)
- The existing PR/MR threads from step 2, if any, with: "Check each open issue on your axis against the current head, including outdated anchors. Use the latest actionable request and any fix marker as leads, not proof. Return the thread ID, verdict (fixed, still open, or unclear), and evidence. Look for distinct new issues within the scope selected in step 2, including defects introduced by fixes. If a finding matches a resolved thread, report the thread ID and the evidence that the issue recurred instead of listing it as new."
- The addendum's Reviewer brief, if any.
- The **scratch rule**: "Do scratch work in your own `mktemp -d "${TMPDIR:-/tmp}/review.XXXXXX"`, and never write into a directory you didn't create."
- "Cite every finding's location as `path:line`; a requirement missing from the code cites its spec line instead, and mechanical-check lines stay as-is. Rank findings most severe first. Stay under <word cap> words; if the cap forces you to drop findings, end with how many lower-severity ones you left out." (Fill in the word cap from step 1.)

**Standards sub-agent prompt** - include:

- The list of standards-source files you found in step 3, **plus the smell baseline and lowered-bar check from step 3** pasted in full, with the addendum's lowered-bar patterns appended - the sub-agent has no other access to it.
- The mechanical-check output from the addendum, if any, with the addendum's note on which lines are hard and which are judgement calls.
- The brief: "Report (a) every place the diff violates a documented standard: cite the standard (file + the rule); (b) any baseline smell you spot: name it and quote the hunk; (c) every lowered-bar move: name it and quote the hunk; and (d) each mechanical-check line, repeated as-is. Distinguish hard violations from judgement calls - documented-standard breaches can be hard, baseline smells are always judgement calls, lowered-bar moves are always hard, and a documented repo standard overrides the baseline. Skip anything tooling enforces, except lowered-bar moves."

**Spec sub-agent prompt** - include:

- The path or fetched contents of the spec.
- The brief: "Report: (a) requirements the spec asked for that are missing or partial; (b) behaviour in the diff that wasn't asked for (scope creep); (c) requirements that look implemented but where the implementation looks wrong. Quote the spec line for each finding."

If the spec is missing, skip the Spec sub-agent and note this in the final report.

**Correctness sub-agent prompt** - include:

- The path or fetched contents of the spec, if any, as the source of the guarantees to break.
- The brief: "Find bugs the diff introduces: wrong logic, off-by-one, unhandled errors or nil/empty cases, races, resource leaks, broken callers, security holes. For each, give a concrete failure scenario - the input or state, and the wrong result or crash it produces. For each guarantee the spec makes about failure, run code that tries to break it, including bad configuration and work left running after success or failure. Report only defects with such a scenario; leave style and spec fidelity to the other reviewers."

**Verification sub-agent** - only when the addendum has a Verification section. Include:

- The addendum's Verification section in full and the diff command, along with the saved diff as described above.
- Step 4's checkout rule.
- The brief: "Run each command in order from that checkout's root. Report pass or fail per command; on a failure, quote the first relevant lines of output and stop. Facts only, no review commentary. Under 200 words."

### 5. Verify the findings

Spawn one fresh verifier per axis that returned findings, all in the same turn. Give each the same saved diff as in step 4, the diff command, the untracked-file list, that axis's sources (the spec for Spec, the standards files for Standards), and the axis's findings - not the reviewer's reasoning beyond each finding itself. Standards findings that are judgement calls and mechanical-check lines go through unverified; send only the rest.

The brief: step 4's scratch and checkout rules, then "Try to disprove each finding against the actual code: read the cited lines and whatever they depend on. Return a verdict per finding: **confirmed** (you could not disprove it), **refuted** (quote the code that disproves it), or **unclear** (say what you couldn't settle). Stay under <word cap> words." (The same cap as the reviewers.)

Verification is done when every sent finding has a verdict. Drop refuted findings, mark unclear ones as **disputed**, and keep confirmed ones as reported. Before updating an existing thread, verify the proposed disposition against the current code and, when relevant, reproduce the original failure or run its regression. The lead accounts for every open thread, including ones no reviewer claimed. A fix marker, renamed file, or outdated anchor alone does not justify resolution.

### 6. Reconcile PR/MR threads

Decide the disposition of every open thread that raised an issue, including threads with a fix marker awaiting verification:

- **Verified fixed**: Resolve the existing thread.
- **Clarification requested**: Answer an unanswered author question on the existing thread. Say what change, if any, is still requested. If you cannot answer, say what is missing or who can answer; do not repeat that reply without new information. Infer roles from the messages, not the login, since both agents may share an account.
- **Still needs work**: Reply on the existing thread with what still fails and what change is needed if a fix claim made since the last actionable reviewer follow-up does not hold up, or if you have materially new evidence. Otherwise leave it open without another comment.
- **Unclear**: Leave it open. If a fix is awaiting verification, reply once per distinct blocker with what could not be checked. Request specific evidence or a reproducer if the author can help; otherwise say what reviewer-side check remains. On reruns report the blocker without repeating the same reply.

If a resolved issue verifiably recurs at the published head and meets the publication threshold below, reopen the original thread and reply with the new evidence and requested change. If reopening is unavailable, post one new anchored thread linking the original; if that is not possible, report the blocker and the original link. If reopening succeeded but the reply failed, report the partial update and retry only the missing reply after checking current state.

**Publication threshold.** When authorized to publish, post one thread per distinct new verified finding with a valid diff anchor. On a re-review, apply a further filter: post only for a material defect or unmet requirement. State the concrete consequence of merging as-is: for example, a wrong result on supported input, missing coverage for a required behavior, or a hard check that would fail. A hypothetical mutation surviving the tests does not by itself make a coverage gap material. Bundle optional improvements, such as wording nits and extra edge-case tests, in the final report as non-blocking instead of opening threads for them. Apply the same materiality bar to reopening resolved threads. Continue to reconcile open threads as specified above.

Deduplicate against prior threads and across axes for publication only; keep the axis reports separate. Report any finding that cannot be anchored.

For report-only or read-only reviews, report these dispositions without writing to the platform. Otherwise re-fetch the PR head, base, and thread history before posting: if the head or effective base changed, re-review before publishing; if a thread changed, reconcile it against the latest replies and resolution state. Use the platform mechanics from step 2 and report only updates that succeeded. Stop before blindly retrying a failed write: check the latest thread state for an already-applied update.

### 7. Aggregate

Once all sub-agents finish, remove the diff file and the temporary directory you created for it. Do this even if no findings needed verification.

Present the reports under `## Standards`, `## Spec`, and `## Correctness` headings, verbatim or lightly cleaned, with step 5's verdicts applied. Do **not** merge or rerank findings across axes - the axes are deliberately separate (see _Why separate axes_). When the verification sub-agent ran, add its report under `## Verification`: it is a gate, not another axis - it states what ran and what failed, and carries no judgement to rerank.

For a PR/MR, record the exact reviewed head and effective base SHAs and whether this was a full or scoped pass. List thread outcomes (resolved, reopened, followed up, left open, and newly posted), with links where possible. In report-only mode, label proposed updates as such. Note any failed updates. On a re-review, say explicitly whether anything still needs to change before merge, and separate optional notes from requested work.

End with a one-line summary: total findings per axis (and how many step 5 refuted), the worst issue _within each axis_ (if any), and whether verification passed when it ran. Don't pick a single winner across axes - that's the reranking the separation exists to prevent.

Once the report and any publishing are done, or whenever the review stops early, park any worktree you took in step 1 with `wt.sh park <path>`.

## Why separate axes

A change can pass one axis and fail another:

- Code that follows every standard but implements the wrong thing → **Standards pass, Spec fail.**
- Code that does exactly what the spec asked but breaks the project's conventions → **Spec pass, Standards fail.**
- Code that is idiomatic and on-spec but crashes on an empty input → **Standards and Spec pass, Correctness fail.**

Reporting them separately stops one axis from masking another.
