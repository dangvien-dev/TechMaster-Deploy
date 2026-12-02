"""Extract-Callers.ps1 against tests/fixtures/tree. Needs PowerShell 7.6.0: set LAN_R5_PWSH=<path to pwsh>.

Without LAN_R5_PWSH the test is SKIPPED (reported as not executed, never as passed).
"""

import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
import audit  # noqa: E402
import callers  # noqa: E402
import fixture_expectations as fx  # noqa: E402

PWSH = os.environ.get("LAN_R5_PWSH", "")


@unittest.skipUnless(PWSH, "LAN_R5_PWSH not set: PowerShell 7.6.0 extractor test NOT EXECUTED")
class Extractor(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        version = subprocess.check_output([PWSH, "--version"], text=True).strip()
        if version != "PowerShell 7.6.0":
            raise AssertionError(f"Expected PowerShell 7.6.0, got {version}")
        with tempfile.TemporaryDirectory(prefix="lan-r5-test-") as scratch:
            cls.records = audit.run_extractor(HERE / "fixtures" / "tree", PWSH, scratch)

    def test_records_match_expected(self):
        got = sorted((r["file"], r["line"], r["kind"], r["helper"], r["context"], r["caller"], r["operand"])
                     for r in self.records)
        self.assertEqual(got, sorted(fx.EXPECTED))

    def test_pipeline_classification(self):
        roles, _ = callers.load_roles(fx.ROLES, fx.TREE, fx.WORKFLOW)
        rows, verdict = callers.classify(self.records, roles, fx.TREE, fx.HELPERS, fx.OPEN, fx.APPS_BRANCH,
                                         fx.LATE_IMPORTS, {}, {})
        self.assertEqual(verdict, "BLOCKER")
        status = {(r["file"], r["line"], r["syntax"]): (r["classification"], r["status"]) for r in rows}
        self.assertEqual(status[("prod/Test-Prod.ps1", 2, "command")], ("PRODUCTION_CALLER", "BLOCKER"))
        self.assertEqual(status[("qa/fixture_helper.ps1", 3, "command")], ("TEST_CALLER", "VERIFIED"))
        self.assertEqual(status[("lib/Core.ps1", 1, "comment")], ("NOT_A_CALL", "VERIFIED"))
        self.assertEqual(status[("lib/Core.ps1", 2, "definition")], ("DEFINITION", "VERIFIED"))
        self.assertEqual(status[("lib/Ui.ps1", 6, "command")], ("APPS_BRANCH_CALLER", "VERIFIED"))
        for key in (("lib/Core.ps1", 4, "string-reference"), ("lib/Ui.ps1", 10, "dynamic-invocation"),
                    ("lib/Ui.ps1", 11, "alias"), ("lib/Ui.ps1", 12, "dynamic-command"),
                    ("lib/Ui.ps1", 13, "variable-reference")):
            self.assertEqual(status[key], ("UNRESOLVED", "UNVERIFIED"), key)


if __name__ == "__main__":
    unittest.main()
