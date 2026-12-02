"""F-02 classification tests (pure Python; run: python3 -I -B -m unittest discover -s <R5>/tests)."""

import copy
from pathlib import Path
import sys
import unittest

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent)]
import callers  # noqa: E402
import fixture_expectations as fx  # noqa: E402


def run(records=None, reviews=(), roles=None, boundaries=None):
    role_map, _ = callers.load_roles(roles or fx.ROLES, fx.TREE, fx.WORKFLOW)
    return callers.classify(records if records is not None else fx.records(), role_map, fx.TREE, fx.HELPERS,
                            fx.OPEN, fx.APPS_BRANCH, fx.LATE_IMPORTS,
                            callers.load_reviews(list(reviews)), boundaries or {})


def pick(rows, file, line, syntax):
    found = [row for row in rows if (row["file"], row["line"], row["syntax"]) == (file, line, syntax)]
    if len(found) != 1:
        raise AssertionError(f"expected one row for {file}:{line} {syntax}, got {found}")
    return found[0]


def review_for(rows, helper=""):
    """Reviews that resolve every open dynamic/string site except BLOCKERs."""
    return [dict(file=row["file"], line=str(row["line"]), column=str(row["column"]), syntax=row["syntax"],
                 helper=helper, operand=row["operand"], disposition="NOT_A_CALLER", rationale="fixture review")
            for row in rows if row["status"] == "UNVERIFIED"]


class RoleManifest(unittest.TestCase):
    def test_test_fixture_without_test_prefix_is_test_by_ci_evidence(self):
        roles, _ = callers.load_roles(fx.ROLES, fx.TREE, fx.WORKFLOW)
        self.assertEqual(roles["qa/fixture_helper.ps1"], "TEST")

    def test_production_file_named_test_prefix_stays_production(self):
        roles, _ = callers.load_roles(fx.ROLES, fx.TREE, fx.WORKFLOW)
        self.assertEqual(roles["prod/Test-Prod.ps1"], "PRODUCTION")

    def test_test_role_without_ci_evidence_is_rejected(self):
        roles = copy.deepcopy(fx.ROLES)
        roles[2].update(role="TEST", evidence="name starts with Test-")
        with self.assertRaisesRegex(ValueError, "without CI evidence"):
            callers.load_roles(roles, fx.TREE, fx.WORKFLOW)

    def test_ci_entry_declared_production_is_rejected(self):
        roles = copy.deepcopy(fx.ROLES)
        roles[3].update(role="PRODUCTION", evidence="fixture")
        with self.assertRaisesRegex(ValueError, "CI entry"):
            callers.load_roles(roles, fx.TREE, fx.WORKFLOW)

    def test_wrong_ci_line_is_rejected(self):
        roles = copy.deepcopy(fx.ROLES)
        roles[3].update(evidence="windows-smoke.yml:L5")
        with self.assertRaisesRegex(ValueError, "must cite"):
            callers.load_roles(roles, fx.TREE, fx.WORKFLOW)

    def test_missing_or_stale_file_is_rejected(self):
        with self.assertRaisesRegex(ValueError, "misses"):
            callers.load_roles(fx.ROLES[:-1], fx.TREE, fx.WORKFLOW)
        roles = copy.deepcopy(fx.ROLES)
        roles[0]["blob"] = "other"
        with self.assertRaisesRegex(ValueError, "blob mismatch"):
            callers.load_roles(roles, fx.TREE, fx.WORKFLOW)


class Classification(unittest.TestCase):
    def setUp(self):
        self.rows, self.verdict = run()

    def test_production_file_named_test_prefix_is_blocker(self):
        row = pick(self.rows, "prod/Test-Prod.ps1", 2, "command")
        self.assertEqual((row["classification"], row["status"]), ("PRODUCTION_CALLER", "BLOCKER"))
        self.assertEqual(self.verdict, "BLOCKER")

    def test_fixture_without_test_prefix_is_test_caller(self):
        row = pick(self.rows, "qa/fixture_helper.ps1", 3, "command")
        self.assertEqual((row["role"], row["classification"]), ("TEST", "TEST_CALLER"))
        self.assertEqual(pick(self.rows, "qa/fixture_helper.ps1", 2, "definition")["classification"],
                         "TEST_DOUBLE_DEFINITION")

    def test_comment_is_not_a_call(self):
        row = pick(self.rows, "lib/Core.ps1", 1, "comment")
        self.assertEqual((row["classification"], row["status"]), ("NOT_A_CALL", "VERIFIED"))

    def test_string_and_variable_references_are_unverified_not_out_of_scope(self):
        for line, syntax in ((4, "string-reference"), (13, "variable-reference")):
            file = "lib/Core.ps1" if line == 4 else "lib/Ui.ps1"
            row = pick(self.rows, file, line, syntax)
            self.assertEqual((row["classification"], row["status"]), ("UNRESOLVED", "UNVERIFIED"))
            self.assertNotEqual(row["boundary"], "OUT_OF_SCOPE")

    def test_definition_is_not_an_invocation(self):
        row = pick(self.rows, "lib/Core.ps1", 2, "definition")
        self.assertEqual(row["classification"], "DEFINITION")
        self.assertFalse(any(r["classification"].endswith("CALLER") and r["file"] == "lib/Core.ps1" for r in self.rows))

    def test_worker_literal_is_the_apps_branch(self):
        row = pick(self.rows, "lib/Ui.ps1", 6, "command")
        self.assertEqual((row["classification"], row["context"]), ("APPS_BRANCH_CALLER", "worker:3"))

    def test_alias_and_dynamic_invocation_are_unverified(self):
        for line, syntax in ((10, "dynamic-invocation"), (11, "alias"), (11, "string-reference"), (12, "dynamic-command")):
            self.assertEqual(pick(self.rows, "lib/Ui.ps1", line, syntax)["status"], "UNVERIFIED")

    def test_inline_scriptblock_and_resolved_loads_are_not_sites(self):
        self.assertFalse([r for r in self.rows if r["file"] == "lib/Ui.ps1" and r["line"] == 9 and r["syntax"] != "command"])
        self.assertFalse([r for r in self.rows if r["syntax"] == "dynamic-load"])

    def test_dynamic_call_outside_the_helper_session_is_not_listed(self):
        self.assertFalse([r for r in self.rows if r["file"] == "other/Standalone.ps1"])

    def test_unresolved_load_is_unverified_and_widens_visibility(self):
        late = dict(fx.LATE_IMPORTS)
        records = fx.records() + [dict(file="other/Standalone.ps1", line=1, column=1, caller="<script>", context="",
                                       kind="dynamic-load", helper="", operand="$somewhere", text="")]
        role_map, _ = callers.load_roles(fx.ROLES, fx.TREE, fx.WORKFLOW)
        rows, _ = callers.classify(records, role_map, fx.TREE, fx.HELPERS, fx.OPEN, fx.APPS_BRANCH, late, {}, {})
        self.assertEqual(pick(rows, "other/Standalone.ps1", 1, "dynamic-load")["status"], "UNVERIFIED")
        self.assertEqual(pick(rows, "other/Standalone.ps1", 2, "dynamic-invocation")["status"], "UNVERIFIED")

    def test_parse_error_in_production_is_unverified(self):
        records = fx.records() + [dict(file="other/Standalone.ps1", line=0, column=0, caller="<script>", context="",
                                       kind="parse-error", helper="", operand="", text="Missing }")]
        rows, _ = run(records)
        self.assertEqual(pick(rows, "other/Standalone.ps1", 0, "parse-error")["status"], "UNVERIFIED")


class Verdict(unittest.TestCase):
    def without_blocker(self):
        return [r for r in fx.records() if r["file"] != "prod/Test-Prod.ps1"]

    def test_open_dynamic_sites_keep_verdict_unverified(self):
        _, verdict = run(self.without_blocker())
        self.assertEqual(verdict, "UNVERIFIED")

    def test_reviewed_sites_prove_apps_only(self):
        rows, _ = run(self.without_blocker())
        rows, verdict = run(self.without_blocker(), review_for(rows))
        self.assertEqual(verdict, "PROVEN_APPS_ONLY")
        self.assertEqual({(r["file"], r["line"]) for r in rows if r["classification"] == "APPS_BRANCH_CALLER"},
                         fx.APPS_BRANCH)

    def test_review_naming_the_helper_as_caller_is_blocker(self):
        rows, _ = run(self.without_blocker())
        reviews = review_for(rows)
        handler = next(r for r in reviews if r["line"] == "10")
        handler.update(disposition="CALLER", helper=fx.OPEN)
        _, verdict = run(self.without_blocker(), reviews)
        self.assertEqual(verdict, "BLOCKER")

    def test_stale_review_is_rejected(self):
        rows, _ = run(self.without_blocker())
        reviews = review_for(rows)
        reviews[0]["operand"] = "changed"
        with self.assertRaisesRegex(ValueError, "Stale"):
            run(self.without_blocker(), reviews)
        reviews = review_for(rows) + [dict(file="lib/Ui.ps1", line="99", column="1", syntax="alias", helper="",
                                           operand="x", disposition="NOT_A_CALLER", rationale="x")]
        with self.assertRaisesRegex(ValueError, "without a matching site"):
            run(self.without_blocker(), reviews)

    def test_missing_apps_branch_caller_is_not_proven(self):
        records = [r for r in self.without_blocker() if not (r["file"] == "lib/Ui.ps1" and r["line"] == 6)]
        rows, _ = run(records)
        _, verdict = run(records, review_for(rows))
        self.assertEqual(verdict, "UNVERIFIED")


if __name__ == "__main__":
    unittest.main()
