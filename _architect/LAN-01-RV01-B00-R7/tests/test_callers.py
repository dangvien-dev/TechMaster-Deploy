"""F-02 classification tests (pure Python; run: python3 -I -B -m unittest discover -s <R7>/tests)."""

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
                            callers.load_reviews(list(reviews), fx.TREE), boundaries or {})


def pick(rows, file, line, syntax):
    found = [row for row in rows if (row["file"], row["line"], row["syntax"]) == (file, line, syntax)]
    if len(found) != 1:
        raise AssertionError(f"expected one row for {file}:{line} {syntax}, got {found}")
    return found[0]


def target_for(row):
    """Target a correct review names (R7: a script run names its real script; only dynamic-invocation takes '-')."""
    if row["syntax"] in callers.LOAD_KINDS:
        return "lib/Core.ps1"
    if row["syntax"] == "script-invoke":
        return fx.SCRIPT_TARGETS[(row["file"], row["line"])]  # KeyError: an unlisted script run fails closed
    return "-" if row["syntax"] == "dynamic-invocation" else ""


def review_for(rows, helper=""):
    """Reviews that resolve every open dynamic/string site except BLOCKERs."""
    return [dict(file=row["file"], line=str(row["line"]), column=str(row["column"]), syntax=row["syntax"],
                 helper=helper, operand=row["operand"], target=target_for(row), disposition="NOT_A_CALLER",
                 rationale="fixture review")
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
        self.assertFalse([r for r in self.rows if r["syntax"] == "dynamic-load" and r["line"] != 16])

    def test_dynamic_call_outside_the_helper_session_is_not_listed(self):
        self.assertFalse([r for r in self.rows if r["file"] == "other/Standalone.ps1"])

    def test_unresolved_load_is_unverified_and_widens_visibility(self):
        late = dict(fx.LATE_IMPORTS)
        records = fx.records() + [dict(file="other/Standalone.ps1", line=1, column=1, caller="<script>", context="",
                                       kind="dynamic-load", helper="", operand="$somewhere", text="")]
        # other/Standalone.ps1 stays out of view until its unresolved load is added (see the R6 tests).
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
                                           operand="x", target="", disposition="NOT_A_CALLER", rationale="x")]
        with self.assertRaisesRegex(ValueError, "without a matching site"):
            run(self.without_blocker(), reviews)

    def test_missing_apps_branch_caller_is_not_proven(self):
        records = [r for r in self.without_blocker() if not (r["file"] == "lib/Ui.ps1" and r["line"] == 6)]
        rows, _ = run(records)
        _, verdict = run(records, review_for(rows))
        self.assertEqual(verdict, "UNVERIFIED")


class R6FailClosed(unittest.TestCase):
    """Regression tests for Architect review 6144982851 (F-02 RETURN FOR REVISION)."""

    def without_blocker(self):
        return [r for r in fx.records() if r["file"] != "prod/Test-Prod.ps1"]

    def status(self, rows, file, line, syntax):
        return pick(rows, file, line, syntax)["status"]

    def test_non_literal_worker_code_is_unverified(self):
        rows, verdict = run(self.without_blocker())
        self.assertEqual(self.status(rows, "lib/Ui.ps1", 15, "worker-dynamic"), "UNVERIFIED")
        self.assertEqual(verdict, "UNVERIFIED")

    def test_code_from_strings_is_listed_where_the_helper_is_not_visible(self):
        rows, _ = run(self.without_blocker())
        self.assertEqual(self.status(rows, "other/Runner.ps1", 1, "worker-dynamic"), "UNVERIFIED")
        self.assertEqual(self.status(rows, "other/Runner.ps1", 3, "dynamic-member"), "UNVERIFIED")
        self.assertFalse([r for r in rows if r["file"] == "other/Runner.ps1" and r["line"] == 2])

    def test_script_invoked_by_a_helper_session_is_visible(self):
        rows, _ = run(self.without_blocker())
        self.assertEqual(self.status(rows, "lib/ScriptB.ps1", 1, "dynamic-invocation"), "UNVERIFIED")
        self.assertFalse([r for r in rows if r["file"] == "lib/Ui.ps1" and r["line"] == 14])  # resolved edge

    def test_without_the_invocation_edge_script_b_is_out_of_view(self):
        records = [r for r in self.without_blocker() if not (r["file"] == "lib/Ui.ps1" and r["line"] in (14, 17))]
        rows, _ = run(records)
        self.assertFalse([r for r in rows if r["file"] == "lib/ScriptB.ps1"])

    def test_unresolved_script_target_is_unverified_and_its_review_adds_the_edge(self):
        records = [r for r in self.without_blocker() if not (r["file"] == "lib/Ui.ps1" and r["line"] == 14)]
        rows, _ = run(records)
        self.assertEqual(self.status(rows, "lib/Ui.ps1", 17, "script-invoke"), "UNVERIFIED")
        self.assertFalse([r for r in rows if r["file"] == "lib/ScriptB.ps1"])
        review = review_for([pick(rows, "lib/Ui.ps1", 17, "script-invoke")])
        review[0]["target"] = "lib/ScriptB.ps1"
        rows, _ = run(records, review)
        self.assertEqual(self.status(rows, "lib/Ui.ps1", 17, "script-invoke"), "VERIFIED")
        self.assertEqual(self.status(rows, "lib/ScriptB.ps1", 1, "dynamic-invocation"), "UNVERIFIED")

    def test_path_form_not_understood_does_not_resolve(self):
        rows, _ = run(self.without_blocker())
        self.assertEqual(self.status(rows, "lib/Ui.ps1", 16, "dynamic-load"), "UNVERIFIED")
        self.assertIsNone(callers.resolve_path(dict(file="lib/Ui.ps1", line=16, operand="(Join-Path $directory 'Core.ps1')"),
                                               {}, fx.TREE))
        self.assertIsNone(callers.resolve_path(dict(file="lib/Ui.ps1", line=1, operand="'Core.ps1'"), {}, fx.TREE))

    def test_review_targets_are_validated(self):
        rows, _ = run(self.without_blocker())
        base = review_for(rows)
        for syntax, target, message in (("dynamic-load", "-", "name its target"), ("script-invoke", "", "name its target"),
                                         ("script-invoke", "lib/Missing.ps1", "not a baseline script"),
                                         ("worker-dynamic", "lib/Core.ps1", "Only load/invocation")):
            reviews = [dict(r) for r in base]
            row = next(r for r in reviews if r["syntax"] == syntax)
            row["target"] = target
            with self.assertRaisesRegex(ValueError, message):
                run(self.without_blocker(), reviews)

    def test_reviewed_load_decides_the_edge_and_stays_in_use(self):
        extra = dict(file="other/Standalone.ps1", line=1, column=1, caller="<script>", context="",
                     kind="dynamic-load", helper="", operand="$somewhere", text="")
        records = self.without_blocker() + [extra]
        rows, _ = run(records)
        self.assertEqual(self.status(rows, "other/Standalone.ps1", 2, "dynamic-invocation"), "UNVERIFIED")
        review = review_for([pick(rows, "other/Standalone.ps1", 1, "dynamic-load")])
        review[0]["target"] = "other/Runner.ps1"  # a file that does not reach the helper definitions
        rows, _ = run(records, review)  # no "reviews without a matching site" error
        self.assertFalse([r for r in rows if r["file"] == "other/Standalone.ps1"])
        review[0]["target"] = "lib/Core.ps1"  # the load reaches the helper: the file is in view again
        rows, _ = run(records, review)
        self.assertEqual(self.status(rows, "other/Standalone.ps1", 2, "dynamic-invocation"), "UNVERIFIED")

    def test_all_sites_reviewed_proves_apps_only(self):
        rows, _ = run(self.without_blocker())
        rows, verdict = run(self.without_blocker(), review_for(rows))
        self.assertEqual(verdict, "PROVEN_APPS_ONLY")
        self.assertFalse([r for r in rows if r["status"] != "VERIFIED"])


class R7ScriptInvokeTarget(unittest.TestCase):
    """Regression tests for Architect review 6145843895 (F-02 RETURN FOR REVISION, script-invoke target)."""

    def without_blocker(self):
        return [r for r in fx.records() if r["file"] != "prod/Test-Prod.ps1"]

    def without_resolved_edge(self):
        """Ui.ps1:17 (`& .\\ScriptB.ps1`, unresolved) becomes the only edge from a helper session to ScriptB."""
        return [r for r in self.without_blocker() if not (r["file"] == "lib/Ui.ps1" and r["line"] == 14)]

    def review(self, syntax, target, operand="$x"):
        return dict(file="lib/Ui.ps1", line="17", column="1", syntax=syntax, helper="", operand=operand,
                    target=target, disposition="NOT_A_CALLER", rationale="fixture review")

    def test_fixture_review_names_the_real_script_target(self):
        rows, _ = run(self.without_blocker())
        reviews = review_for(rows)
        invoke = [r for r in reviews if r["syntax"] == "script-invoke"]
        self.assertEqual([(r["file"], r["line"], r["target"]) for r in invoke], [("lib/Ui.ps1", "17", "lib/ScriptB.ps1")])
        self.assertFalse([r for r in reviews if r["target"] == "-" and r["syntax"] != "dynamic-invocation"])
        with self.assertRaises(KeyError):
            target_for(dict(file="lib/Ui.ps1", line=99, syntax="script-invoke"))

    def test_script_invoke_review_with_dash_is_rejected(self):
        rows, _ = run(self.without_blocker())
        reviews = review_for(rows)
        next(r for r in reviews if r["syntax"] == "script-invoke")["target"] = "-"
        with self.assertRaisesRegex(ValueError, "script-invoke must name its target script"):
            run(self.without_blocker(), reviews)
        with self.assertRaisesRegex(ValueError, "script-invoke must name its target script"):
            callers.load_reviews([self.review("script-invoke", "-")], fx.TREE)

    def test_dash_is_rejected_for_every_load_kind(self):
        for syntax in sorted(callers.LOAD_KINDS):
            with self.assertRaisesRegex(ValueError, "must name its target script"):
                callers.load_reviews([self.review(syntax, "-")], fx.TREE)

    def test_graph_never_drops_a_script_invoke_edge(self):
        """Defence in depth: a review dict that bypassed load_reviews still cannot drop the edge."""
        records = self.without_resolved_edge()
        roles, _ = callers.load_roles(fx.ROLES, fx.TREE, fx.WORKFLOW)
        site = pick(run(records)[0], "lib/Ui.ps1", 17, "script-invoke")
        key = ("lib/Ui.ps1", 17, site["column"], "script-invoke")
        bad = {key: dict(self.review("script-invoke", "-", site["operand"]))}
        with self.assertRaisesRegex(ValueError, "cannot drop its script target"):
            callers.load_graph(records, fx.LATE_IMPORTS, fx.TREE, roles, bad)

    def test_dash_is_allowed_only_for_a_non_script_dynamic_invocation(self):
        self.assertIn(("lib/Ui.ps1", 17, 1, "dynamic-invocation"),
                      callers.load_reviews([self.review("dynamic-invocation", "-", "$handler")], fx.TREE))
        for operand in (".\\Other.ps1", "(Join-Path $PSScriptRoot 'X.PS1')"):
            with self.assertRaisesRegex(ValueError, "Operand names a script"):
                callers.load_reviews([self.review("dynamic-invocation", "-", operand)], fx.TREE)

    def test_named_target_must_be_a_baseline_ps1(self):
        for target, message in (("lib/Missing.ps1", "not a baseline script"), ("lib/Core.psm1", "not a .ps1"),
                                ("lib", "not a .ps1")):
            with self.assertRaisesRegex(ValueError, message):
                callers.load_reviews([self.review("script-invoke", target)], fx.TREE)
        with self.assertRaisesRegex(ValueError, "not a baseline script"):
            callers.load_reviews([self.review("script-invoke", "lib/ScriptB.ps1")], None)

    def test_reviewed_script_invoke_puts_its_target_in_view(self):
        records = self.without_resolved_edge()
        rows, verdict = run(records)
        self.assertEqual(pick(rows, "lib/Ui.ps1", 17, "script-invoke")["status"], "UNVERIFIED")
        self.assertFalse([r for r in rows if r["file"] == "lib/ScriptB.ps1"])  # not yet in view
        self.assertEqual(verdict, "UNVERIFIED")
        reviews = callers.load_reviews(review_for(rows), fx.TREE)
        roles, _ = callers.load_roles(fx.ROLES, fx.TREE, fx.WORKFLOW)
        edges, _ = callers.load_graph(records, fx.LATE_IMPORTS, fx.TREE, roles, reviews)
        self.assertIn("lib/ScriptB.ps1", edges["invoke"]["lib/Ui.ps1"])
        definers = {r["file"] for r in records if r["kind"] == "definition" and roles[r["file"]] != "TEST"}
        self.assertIn("lib/ScriptB.ps1", callers.visible_files(edges, [], definers))

    def test_dynamic_site_inside_the_invoked_script_is_not_silently_omitted(self):
        records = self.without_resolved_edge()
        first, _ = run(records)
        reviews = review_for(first)  # every site open before the edge existed, incl. Ui.ps1:17 -> ScriptB
        rows, verdict = run(records, reviews)
        self.assertEqual(pick(rows, "lib/Ui.ps1", 17, "script-invoke")["status"], "VERIFIED")
        self.assertEqual(pick(rows, "lib/ScriptB.ps1", 1, "dynamic-invocation")["status"], "UNVERIFIED")
        self.assertEqual(verdict, "UNVERIFIED")  # the newly visible site keeps the verdict open
        rows, verdict = run(records, reviews + review_for(rows))
        self.assertEqual(pick(rows, "lib/ScriptB.ps1", 1, "dynamic-invocation")["status"], "VERIFIED")
        self.assertEqual(verdict, "PROVEN_APPS_ONLY")


if __name__ == "__main__":
    unittest.main()
