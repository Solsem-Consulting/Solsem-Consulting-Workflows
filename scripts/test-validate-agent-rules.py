import runpy
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest


validator = runpy.run_path(str(Path(__file__).with_name("validate-agent-rules.py")))
check_repository = validator["check_repository"]
shared_block = validator["shared_block"]

CANONICAL = "## Shared agent rules\n\n<!-- solsem-agent-rules:v1 -->\n\n- Leave releases to the owner."
POLICY = f"## Shared block in `AGENTS.md`\n\n```\n{CANONICAL}\n```\n"


class ValidatorTests(unittest.TestCase):
    def setUp(self):
        self.directory = TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.workspace = Path(self.directory.name)
        self.repo = self.workspace / "Repo"
        self.write("AGENTS.md", f"# Repo\n\n{CANONICAL}\n")
        self.write("CLAUDE.md", "# Claude\n\n@AGENTS.md\n")
        self.write(".claude/settings.json", '{"outputStyle":"Caveman"}')
        self.write(".claude/output-styles/caveman.md", "---\nname: Caveman\n---\n\nBe concise.\n")

    def write(self, path, contents):
        target = self.repo / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(contents, encoding="utf-8")

    def check(self):
        return check_repository(self.repo, shared_block(POLICY), self.workspace)

    def test_valid_checkout_with_sibling_references(self):
        target = self.workspace / "Sibling" / "docs" / "a b.md"
        target.parent.mkdir(parents=True)
        target.touch()
        self.write(
            "AGENTS.md",
            f"# Repo\n\n{CANONICAL}\n\n"
            "`../Sibling` and [guide](../Sibling/docs/a%20b.md#heading)\n",
        )
        self.assertEqual(self.check(), [])
        target.unlink()
        self.assertIn("Missing path in sibling checkout: ../Sibling/docs/a b.md", self.check())

    def test_missing_sibling_and_missing_path_are_distinct_errors(self):
        (self.workspace / "Sibling").mkdir()
        self.write("AGENTS.md", f"{CANONICAL}\n\n`../Missing`, `../Sibling/missing.md`\n")
        errors = self.check()
        self.assertTrue(any("Missing sibling checkout for ../Missing" in error for error in errors))
        self.assertIn("Missing path in sibling checkout: ../Sibling/missing.md", errors)

    def test_changed_block_and_legacy_heading_are_rejected(self):
        self.write("AGENTS.md", CANONICAL + " (except on Friday)\n\n## Shared operating baseline\n")
        errors = self.check()
        self.assertTrue(any("must contain the canonical shared block" in error for error in errors))
        self.assertIn("Legacy heading in AGENTS.md: ## Shared operating baseline", errors)

    def test_missing_marker_and_commented_out_import_are_rejected(self):
        self.write("AGENTS.md", CANONICAL.replace("<!-- solsem-agent-rules:v1 -->\n\n", ""))
        self.write("CLAUDE.md", "```text\n@AGENTS.md\n```\n\n<!--\n@AGENTS.md\n-->\n")
        self.assertEqual(len(self.check()), 2)

    def test_empty_style_and_invalid_settings_are_rejected(self):
        self.write(".claude/output-styles/caveman.md", "")
        self.write(".claude/settings.json", "")
        self.assertEqual(len(self.check()), 2)

    def test_missing_style_is_rejected(self):
        (self.repo / ".claude/output-styles/caveman.md").unlink()
        self.assertTrue(any("Cannot read .claude/output-styles/caveman.md" in error for error in self.check()))


if __name__ == "__main__":
    unittest.main()
