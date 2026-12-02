"""F-01 / O-01 recurrence tests against committed R5 ledgers and the Boundary Matrix (pure Python).

Ledger sets checked: the R7 set (once generated), the R6 set and the R5 set accepted for F-01/O-01. Every present set must satisfy the same invariants.
"""

import copy
import csv
from pathlib import Path
import sys
import unittest

R5 = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(R5))
import audit  # noqa: E402


# R7 ledgers once generated, plus the R6 and R5 ledgers accepted for F-01/O-01 (Architect review 6145843895).
LEDGER_SETS = [path for path in (R5, R5.with_name("LAN-01-RV01-B00-R6"), R5.with_name("LAN-01-RV01-B00-R5"))
               if (path / "Candidates.tsv").exists()]


def table(folder, name):
    with (folder / name).open(encoding="utf-8", newline="") as stream:
        rows = list(csv.DictReader(stream, delimiter="\t"))
    for row in rows:
        if "line" in row and row["line"].isdigit():
            row["line"] = int(row["line"])
    return rows


class Recurrence(unittest.TestCase):
    folder = LEDGER_SETS[0]

    @classmethod
    def setUpClass(cls):
        cls.scope = {row["file"]: row for row in table(cls.folder, "Scope.tsv")}
        cls.candidates = table(cls.folder, "Candidates.tsv")
        cls.shared = table(cls.folder, "SharedViewEdges.tsv")
        cls.matrix = (R5 / "Dependency-Boundary-Matrix.md").read_text(encoding="utf-8")

    def check(self, candidates=None, shared=None, matrix=None):
        audit.check_invariants(candidates or self.candidates)
        audit.check_consistency(self.scope, candidates or self.candidates, shared or self.shared, matrix or self.matrix)

    def mutate(self, select, **changes):
        rows = copy.deepcopy(self.candidates)
        hit = [row for row in rows if select(row)]
        self.assertTrue(hit)
        hit[0].update(changes)
        return rows

    def test_committed_ledgers_are_consistent(self):
        self.check()

    def test_f01_shared_view_site_out_of_scope_fails(self):
        rows = self.mutate(lambda r: r["file"] == audit.UI and r["line"] == 18
                           and r["callee"] == "Test-DeployDefaultAppChoice", boundary="OUT_OF_SCOPE")
        with self.assertRaisesRegex(ValueError, "F-01"):
            self.check(rows)
        with self.assertRaisesRegex(ValueError, "contradict"):
            audit.check_consistency(self.scope, rows, self.shared, self.matrix)

    def test_o01_inversion_fails(self):
        rows = self.mutate(lambda r: r["file"] == audit.UI and r["line"] == 184 and not r["context"]
                           and r["boundary"] != "N/A", boundary="OUT_OF_SCOPE")
        with self.assertRaisesRegex(ValueError, "O-01"):
            self.check(rows)
        rows = self.mutate(lambda r: r["file"] == audit.UI and r["context"] == "scriptblock:190", boundary="CORE_DEPENDENCY")
        with self.assertRaisesRegex(ValueError, "O-01"):
            self.check(rows)

    def test_f02_apps_body_in_scope_fails(self):
        rows = self.mutate(lambda r: r["file"] == audit.CORE_FILE and r["caller"] == audit.APPS_ONLY_FUNCTION,
                           boundary="CORE_DEPENDENCY")
        with self.assertRaisesRegex(ValueError, "F-02"):
            self.check(rows)

    def test_shared_edge_contradiction_fails(self):
        rows = self.mutate(lambda r: r["file"] == audit.UI and r["line"] == 177 and r["boundary"] != "N/A",
                           boundary="OUT_OF_SCOPE")
        with self.assertRaisesRegex(ValueError, "SharedViewEdges"):
            audit.check_consistency(self.scope, rows, self.shared, self.matrix)

    def test_scope_disagreeing_with_edge_fails(self):
        scope = copy.deepcopy(self.scope)
        scope[audit.UI]["boundary"] = "OUT_OF_SCOPE"
        with self.assertRaisesRegex(ValueError, "Scope disagree"):
            audit.check_consistency(scope, self.candidates, self.shared, self.matrix)

    def test_matrix_drift_fails(self):
        label, written = audit.DECISIONS[0][:2]
        matrix = self.matrix.replace(f"| {label} | {written} |", f"| {label} | OUT_OF_SCOPE |")
        with self.assertRaisesRegex(ValueError, "Dependency-Boundary-Matrix"):
            audit.check_consistency(self.scope, self.candidates, self.shared, matrix)


for _index, _folder in enumerate(LEDGER_SETS[1:], 1):
    globals()[f"Recurrence{_index}"] = type(f"Recurrence{_index}", (Recurrence,), {"folder": _folder})


if __name__ == "__main__":
    unittest.main()
