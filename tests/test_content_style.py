from __future__ import annotations

import re
import unittest
from pathlib import Path

SOURCE_ROOT = Path(__file__).resolve().parents[1]
CONTENT_ROOT = SOURCE_ROOT / "content"

# A list item (`-`, `*`, or `N.` marker, any indentation) opening with a bold span.
LIST_BOLD = re.compile(r"^\s*(?:[-*]|\d+\.)\s+\*\*(?P<label>.+?)\*\*(?P<rest>.*)$")
# What may sit between the bold label and its separator: nothing, or a single
# parenthetical optionally preceded by one word.
QUALIFIER = r"(?:(?:\s+\S+)?\s+\([^)]*\))?"
DASH_AFTER_LABEL = re.compile(rf"^{QUALIFIER}\s+[-\u2013\u2014]\s")
LOWERCASE_AFTER_COLON = re.compile(rf"^{QUALIFIER}:\s+[a-z]")


def bad_lead_in(line: str) -> bool:
    """Return True when a list item's bold lead-in is not `**Label**: Text`."""
    match = LIST_BOLD.match(line)
    if match is None:
        return False
    label, rest = match["label"], match["rest"]
    has_text = rest.strip() != ""
    is_quote = label.startswith('"')
    return (
        (has_text and not is_quote and label.endswith((".", "!", ":")))
        or DASH_AFTER_LABEL.match(rest) is not None
        or LOWERCASE_AFTER_COLON.match(rest) is not None
    )


def offenders(text: str) -> list[tuple[int, str]]:
    """Return (line number, line) for every list item with a bad bold lead-in."""
    return [(number, line) for number, line in enumerate(text.splitlines(), start=1) if bad_lead_in(line)]


def scan_content(root: Path) -> list[str]:
    """Return `path:line: <line>` for every offender in `root/**/*.md`."""
    return [
        f"{path.relative_to(SOURCE_ROOT)}:{number}: {line}"
        for path in sorted(root.rglob("*.md"))
        for number, line in offenders(path.read_text(encoding="utf-8"))
    ]


class BoldLeadInCheckerTests(unittest.TestCase):
    BAD = (
        "- **Label.** Text follows the period.",
        "- **Label** \u2013 text after an en dash.",
        "- **Label** \u2014 text after an em dash.",
        "- **Label!** Text follows the exclamation.",
        "* **Label** - text after a dash.",
        "1. **A ref** (commit SHA, branch) - use it as given.",
        "- **Status** frontmatter (`proposed | accepted`) - useful later.",
        "- **Label:** Colon inside the bold.",
        "- **Label**: lowercase after the colon.",
        "- **A PR** (number or link): lowercase after the parenthetical.",
        "   - **Nested**: lowercase in an indented item.",
        "12. **Numbered.** Text after the period.",
    )
    GOOD = (
        "- **Label**: Capital after the colon.",
        "- **A ref** (commit SHA, branch): Use it as given.",
        "- **What are the inputs and outputs?** Actual bytes, actual types.",
        '1. **"Software is a platform."** Hardware is the platform.',
        "1. **Accept dependencies, don't create them.**",
        "5. **Apply the outcome**:",
        "**Door:** <one-way or two-way>",
        "**Label** - not a list item.",
        "- **Before**: <screenshot/output/failing test run>",
        "- **Create an issue**: `glab issue create`.",
        "- **Don't** reference file paths - they go stale",
        "- **`GLOSSARY-MAP.md`** at the repo root if it exists - it points elsewhere.",
        "- **Depth** is a property of a **Module**.",
        "2. **Branch - is this a multi-session build?**",
        "- **Yes** → **`/to-spec`** (turn the thread into a spec).",
        "- plain item with **bold.** later in the line",
    )

    def test_flags_each_bad_form(self) -> None:
        for line in self.BAD:
            with self.subTest(line=line):
                self.assertTrue(bad_lead_in(line))

    def test_spares_each_allowed_form(self) -> None:
        for line in self.GOOD:
            with self.subTest(line=line):
                self.assertFalse(bad_lead_in(line))

    def test_offenders_reports_line_numbers_including_fenced_blocks(self) -> None:
        text = "Intro\n\n```markdown\n- **Before:** Shot\n```\n- **Ok**: Fine\n"
        self.assertEqual(offenders(text), [(4, "- **Before:** Shot")])

    def test_content_list_items_use_label_colon_capital_lead_ins(self) -> None:
        found = scan_content(CONTENT_ROOT)
        self.assertEqual(found, [], "bad bold list lead-ins:\n" + "\n".join(found))


if __name__ == "__main__":
    unittest.main()
