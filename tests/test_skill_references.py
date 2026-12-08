from __future__ import annotations

import re
import unittest
from pathlib import Path

SKILLS_ROOT = Path(__file__).resolve().parents[1] / "content/skills"

# "the `grilling` skill", "`grilling` and `domain-modeling` skills", "the `/tdd` skill's".
SKILL_MENTION = re.compile(r"`/?(?P<first>[a-z0-9-]+)`(?: and `/?(?P<second>[a-z0-9-]+)`)? skills?\b")
# "../grilling/SKILL.md", resolved against the directory of the file that names it.
SKILL_PATH = re.compile(r"(?:\.\./)+[a-z0-9-]+/SKILL\.md")


def missing_paths(line: str, skill_names: set[str]) -> list[str]:
    """Return each skill the line calls "the `x` skill" without naming `../x/SKILL.md`."""
    missing = []
    for match in SKILL_MENTION.finditer(line):
        for name in (match["first"], match["second"]):
            if name in skill_names and f"../{name}/SKILL.md" not in line:
                missing.append(name)
    return missing


class SkillReferenceTests(unittest.TestCase):
    def setUp(self) -> None:
        self.skill_names = {path.parent.name for path in SKILLS_ROOT.glob("*/SKILL.md")}
        self.documents = sorted(SKILLS_ROOT.rglob("*.md"))
        self.assertTrue(self.skill_names, "found no skills; is SKILLS_ROOT right?")

    def test_skill_mentions_carry_their_path(self) -> None:
        offenders = [
            f"{document.relative_to(SKILLS_ROOT)}:{number}: `{name}`"
            for document in self.documents
            for number, line in enumerate(document.read_text().splitlines(), start=1)
            for name in missing_paths(line, self.skill_names)
        ]
        self.assertEqual(offenders, [], "name each skill by path, e.g. the `x` skill (`../x/SKILL.md`)")

    def test_skill_paths_resolve(self) -> None:
        offenders = [
            f"{document.relative_to(SKILLS_ROOT)}:{number}: {match[0]}"
            for document in self.documents
            for number, line in enumerate(document.read_text().splitlines(), start=1)
            for match in SKILL_PATH.finditer(line)
            if not (document.parent / match[0]).is_file()
        ]
        self.assertEqual(offenders, [], "each skill path must resolve from the file that names it")

    def test_no_skill_tool_loading(self) -> None:
        offenders = [
            f"{document.relative_to(SKILLS_ROOT)}:{number}"
            for document in self.documents
            for number, line in enumerate(document.read_text().splitlines(), start=1)
            if "skill tool" in line.lower()
        ]
        self.assertEqual(offenders, [], "reach other skills by path, not through a skill-loading tool")

    def test_matcher(self) -> None:
        names = {"grilling", "domain-modeling"}
        self.assertEqual(missing_paths("Load the `grilling` skill.", names), ["grilling"])
        self.assertEqual(missing_paths("Read the `grilling` skill (`../grilling/SKILL.md`).", names), [])
        self.assertEqual(
            missing_paths("Load the `grilling` and `domain-modeling` skills (`../grilling/SKILL.md`).", names),
            ["domain-modeling"],
        )
        self.assertEqual(missing_paths("the `/grilling` skill's method", names), ["grilling"])
        self.assertEqual(missing_paths("tell the user to run `/grilling`", names), [])
        self.assertEqual(missing_paths("the `unknown` skill", names), [])


if __name__ == "__main__":
    unittest.main()
