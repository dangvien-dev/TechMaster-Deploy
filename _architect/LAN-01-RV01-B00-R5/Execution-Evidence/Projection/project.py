"""Dry-run of R5 classification on R4 AST rows. NOT a reproduction (no PowerShell)."""
import csv, sys, importlib.util
from collections import Counter
from pathlib import Path
r5 = Path(sys.argv[1]); out = Path(sys.argv[2]); out.mkdir(parents=True, exist_ok=True)
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("r5", r5 / "audit.py"); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
engine = m.load_r3(); scope = m.load_scope(engine)
reviews = m.read(r5 / "R3-Boundary-Review.tsv"); reviewed = {m.site(r): r for r in reviews}
old_by_pos = {k[:-1]: v for k, v in reviewed.items()}
rows = m.read(r5.with_name("LAN-01-RV01-B00-R4") / "Candidates.tsv")
diff = []; new = []
for r in rows:
    row = dict(r); row["line"] = int(row["line"]); row["column"] = int(row["column"])
    prev = old_by_pos.get(m.site(row)[:-1])
    b, why = m.architecture(row, scope, prev)
    if row["kind"] in {"definition", "catch"}:
        b, why = "N/A", "Structural anchor; dependency calls inside it are mapped separately."
    row["boundary"], row["boundary_rationale"] = b, why
    row["matrix_section"] = m.matrix_section(row)
    new.append(row)
    if (b, row["matrix_section"]) != (r["boundary"], r["matrix_section"]):
        diff.append(dict(file=r["file"], line=r["line"], column=r["column"], kind=r["kind"], caller=r["caller"], callee=r["callee"],
                         r4_boundary=r["boundary"], projected_r5_boundary=b, r4_section=r["matrix_section"], projected_r5_section=row["matrix_section"], projected_rationale=why))
m.check_invariants(new)
shared = m.shared_view_edges(engine, scope, new)
apps = m.apps_call_sites(engine, scope, new)
engine.write_table(out / "Projected-Row-Diff.tsv", tuple(diff[0]), diff)
engine.write_table(out / "Projected-AppsCallSites.tsv", tuple(apps[0]), apps)
engine.write_table(out / "Projected-SharedViewEdges.tsv", tuple(shared[0]), shared)
print("rows", len(new), "changed", len(diff))
print("R4 boundaries", Counter(r["boundary"] for r in rows))
print("projected", Counter(r["boundary"] for r in new))
print("diff", Counter((d["r4_boundary"], d["projected_r5_boundary"]) for d in diff))
print("apps", Counter((a["helper"], a["site"], a["boundary"]) for a in apps))
print("shared", len(shared))
