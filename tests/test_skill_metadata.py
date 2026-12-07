from __future__ import annotations

import unittest
from pathlib import Path

SKILLS_ROOT = Path(__file__).resolve().parents[1] / "content/skills"


def frontmatter(skill_md: Path) -> list[str]:
    lines = skill_md.read_text().splitlines()
    if not lines or lines[0] != "---":
        return []
    end = lines.index("---", 1)
    return lines[1:end]


def disables_implicit_invocation(openai_yaml: Path) -> bool:
    """True when the file sets policy.allow_implicit_invocation to false."""
    in_policy = False
    for line in openai_yaml.read_text().splitlines():
        if not line.strip() or line.lstrip().startswith("#"):
            continue
        if not line[0].isspace():
            in_policy = line.rstrip() == "policy:"
        elif in_policy and line.strip() == "allow_implicit_invocation: false":
            return True
    return False


class SkillMetadataTests(unittest.TestCase):
    def test_user_invoked_skills_disable_implicit_invocation_on_codex(self) -> None:
        user_invoked = [
            skill_md.parent
            for skill_md in sorted(SKILLS_ROOT.glob("*/SKILL.md"))
            if "disable-model-invocation: true" in frontmatter(skill_md)
        ]
        self.assertTrue(user_invoked, "found no user-invoked skills; is SKILLS_ROOT right?")
        for skill in user_invoked:
            with self.subTest(skill=skill.name):
                openai_yaml = skill / "agents/openai.yaml"
                self.assertTrue(openai_yaml.is_file(), f"{openai_yaml} is missing")
                self.assertTrue(
                    disables_implicit_invocation(openai_yaml),
                    f"{openai_yaml} must set policy.allow_implicit_invocation: false",
                )


if __name__ == "__main__":
    unittest.main()
