---
name: tdd
description: Test-driven development. Use when the user wants to build features or fix bugs test-first, mentions "red-green-refactor", or wants integration tests.
---

# Test-Driven Development

TDD is the red → green → refactor loop. This skill is the reference that makes that loop produce tests worth keeping: what a good test is, where tests go, the anti-patterns, and the rules of the loop. Every section applies on every cycle - consult them before and during the loop, not after.

When exploring the codebase, read `GLOSSARY.md` (if it exists) so test names and interface vocabulary match the project's domain language, and respect ADRs in the area you're touching.

## What a good test is

Tests verify behavior through public interfaces, not implementation details. Code can change entirely; tests shouldn't. A good test reads like a specification - "user can checkout with valid cart" tells you exactly what capability exists - and survives refactors because it doesn't care about internal structure.

See [tests.md](tests.md) for examples and [mocking.md](mocking.md) for mocking guidelines.

## Seams - where tests go

A **seam** is the public boundary you test at: the interface where you observe behavior without reaching inside. Tests live at seams, never against internals.

**Test only at pre-agreed seams.** Before writing any test, write down the seams under test and confirm them with whoever gave you this work: the user, or the agent that briefed you. If you can't ask them mid-task, end your turn with the question. No test is written at an unconfirmed seam. You can't test everything - agreeing the seams up front is how testing effort lands on the critical paths and complex logic instead of every edge case.

Ask: "What's the public interface, and which seams should we test?" Give each proposed seam a one-line note on what it catches and what it misses. When the change adds or alters a runnable program, propose one seam that starts it the way users do.

When the shape of that interface is itself in question - how deep the module is, where the seam belongs, what the interface should expose - load the `codebase-design` skill (on Claude Code, call the Skill tool with "codebase-design"; elsewhere, read its `SKILL.md`) for the vocabulary. It is a reference to consult, not a session to run.

## Anti-patterns

- **Implementation-coupled** - mocks internal collaborators, tests private methods, or verifies through a side channel (querying the database instead of using the interface). The tell: the test breaks when you refactor but behavior hasn't changed.
- **Tautological** - the assertion recomputes the expected value the way the code does (`expect(add(a, b)).toBe(a + b)`, a snapshot derived by hand the same way, a constant asserted equal to itself), so it passes by construction and can never disagree with the code. Expected values must come from an independent source of truth - a known-good literal, a worked example, the spec.
- **Horizontal slicing** - writing all tests first, then all implementation. Bulk tests verify _imagined_ behavior: you test the _shape_ of things rather than user-facing behavior, the tests go insensitive to real changes, and you commit to test structure before understanding the implementation. Work in **vertical slices** instead - one test → one implementation → repeat, each test a **tracer bullet** that responds to what the last cycle taught you.

## Rules of the loop

- **Red before green.** Write the failing test first and watch it fail for the intended reason: the missing behaviour, not a typo or a broken import. Then write only enough code to pass it. Don't anticipate future tests or add speculative features.
- **Red without the fix.** When the fix is already written, show the test going red by reverting exactly the fix's lines (a reverse patch of its hunk, or `sed` on those lines), then restore them. A whole-file stash or checkout reverts every other edit in that file too.
- **One slice at a time.** One seam, one test, one minimal implementation per cycle.
- **Refactor on green.** Once a slice is green, tidy that slice's code against the smell baseline in step 3 of the `code-review` skill (`../code-review/SKILL.md`, relative to this skill's folder; read the list, don't run the review), while you still know why every piece is there. Keep it small and scoped to the slice just written. Tests stay unchanged and green: an edit that needs a test change isn't a refactor.
