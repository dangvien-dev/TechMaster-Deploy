#!/usr/bin/env python3
"""Cross-document consistency check for the RV04 design records (static, read-only).

Run from this directory:  python3 -I check_rv04_consistency.py
Exit 0 = no finding; exit 1 = findings printed. Reads only the Markdown files next to it.
"""
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
DOCS = {
    "spec": "RV04-REMEDIATION-SPEC.md",
    "test": "RV04-TEST-MATRIX.md",
    "acc": "RV04-ACCEPTANCE.md",
    "plan": "RV04-IMPLEMENTATION-PLAN.md",
    "rec": "RV04-RECURRENCE.md",
    "readme": "README.md",
}
TEXT = {k: (HERE / v).read_text(encoding="utf-8") for k, v in DOCS.items()}
findings = []


def fail(msg):
    findings.append(msg)


def section(text, start, stop_prefix="## "):
    """Return text from heading line `start` up to the next heading of the same or higher level."""
    lines = text.splitlines()
    out, on = [], False
    level = len(start) - len(start.lstrip("#"))
    for line in lines:
        if line.startswith(start):
            on = True
            continue
        if on and line.startswith("#"):
            lvl = len(line) - len(line.lstrip("#"))
            if lvl <= level:
                break
        if on:
            out.append(line)
    return "\n".join(out)


ID_RE = r"(?:IF|FN|RC|SC|RG)-\d{2}[ab]?"
# 1. Runtime tests: numbered rows "| n | RV04-XX-.. |" in TEST-MATRIX section 5.
runtime_rows = re.findall(r"^\| (\d+) \| RV04-(" + ID_RE + r") \|()", TEXT["test"], re.M)
runtime = [r[1] for r in runtime_rows]
nums = [int(r[0]) for r in runtime_rows]
if nums != list(range(1, len(nums) + 1)):
    fail(f"runtime test numbering not sequential: {nums}")
if len(set(runtime)) != len(runtime):
    fail("duplicate runtime test IDs")
row_class = {}
# class column: locate per row by splitting the table row.
for line in TEXT["test"].splitlines():
    m = re.match(r"^\| (\d+) \| RV04-(" + ID_RE + r") \|", line)
    if m:
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        klass = next((c for c in cells if c in ("RED-B", "GUARD", "GUARD+RED-I", "N/A")), None)
        basis = next((c for c in cells if c.startswith(("runtime-confirmed", "source-predicted", "—"))), None)
        if klass is None:
            fail(f"{m.group(2)}: no baseline class")
        if klass == "RED-B" and (basis is None or basis.startswith("—")):
            fail(f"{m.group(2)}: RED-B without runtime-confirmed/source-predicted basis")
        row_class[m.group(2)] = (klass, re.match(r"[a-z\-—]+", basis).group(0) if basis else None)

static = re.findall(r"^\| \d+ \| RV04-(ST-\d{2}) \|", TEXT["test"], re.M)
ci = re.findall(r"^\| \d+ \| RV04-(CI-\d{2}) \|", TEXT["test"], re.M)
defined = set(runtime) | set(static) | set(ci)

# 2. Expected totals.
n_rt, n_st, n_ci = len(runtime), len(static), len(ci)
n_na = sum(1 for k, _ in row_class.values() if k == "N/A")
red, green = (n_rt - n_na) * 3, n_rt * 3
print(f"runtime={n_rt} static={n_st} ci={n_ci} total={n_rt + n_st + n_ci} red={n_rt - n_na}x3={red} green={n_rt}x3={green}")
expect = {"runtime": 32, "static": 8, "ci": 7}
for k, v in (("runtime", n_rt), ("static", n_st), ("ci", n_ci)):
    if v != expect[k]:
        fail(f"{k} count {v} != {expect[k]}")
for key in ("test", "acc", "plan", "readme"):
    for m in re.finditer(r"(\d+) test × 3 = (\d+) process", TEXT[key]):
        a, b = int(m.group(1)), int(m.group(2))
        if a * 3 != b or a not in (n_rt, n_rt - n_na):
            fail(f"{DOCS[key]}: '{m.group(0)}' inconsistent (runtime {n_rt}, red {n_rt - n_na})")
    for m in re.finditer(r"(\d+) process", TEXT[key]):
        if int(m.group(1)) not in (red, green):
            fail(f"{DOCS[key]}: process count {m.group(1)} not in ({red}, {green})")

# 3. Every referenced test ID exists (prefix RV04- optional).
# Retired IDs (renamed in a later revision) may appear only on a line that names the revision they belong to.
RETIRED = {"SC-07": "Rev 02"}
for key, text in TEXT.items():
    for line in text.splitlines():
        for tid in sorted(set(re.findall(r"\b(" + ID_RE + r"|ST-\d{2}|CI-\d{2})\b", line))):
            if tid in defined:
                continue
            if tid in RETIRED and RETIRED[tid] in line:
                continue
            fail(f"{DOCS[key]}: undefined test ID {tid}")

# 4. Assertions.
a_defined = set(re.findall(r"^\| (A\d{2}) \|", TEXT["test"], re.M))
if a_defined != {f"A{i:02d}" for i in range(1, 24)}:
    fail(f"assertions defined {sorted(a_defined)} != A01..A23")
for key, text in TEXT.items():
    for a in set(re.findall(r"\bA\d{2}\b", text)):
        if a not in a_defined:
            fail(f"{DOCS[key]}: undefined assertion {a}")

# 5. RQ defined in spec and traced in acceptance section 5.
rq_def = re.findall(r"^\| \*\*(RQ-\d{2})\*\* \|", TEXT["spec"], re.M)
if rq_def != [f"RQ-{i:02d}" for i in range(1, 19)]:
    fail(f"spec RQ list {rq_def} != RQ-01..RQ-18")
trace = section(TEXT["acc"], "## 5.")
for rq in rq_def:
    m = re.search(r"^\| " + rq + r" \| ([^|]+) \| ([^|]+) \| ([^|]+) \|", trace, re.M)
    if not m:
        fail(f"{rq}: no trace row")
        continue
    if not re.search(r"A\d{2}", m.group(2)):
        fail(f"{rq}: no assertion")
    if not re.search(r"AC-\d{2}", m.group(3)):
        fail(f"{rq}: no AC")
    if not (re.search(ID_RE + r"|ST-\d{2}", m.group(1)) or "Mọi runtime test" in m.group(1)):
        fail(f"{rq}: no test")

# 6. AC defined / referenced.
ac_def = set(re.findall(r"^\| (AC-\d{2}) \|", TEXT["acc"], re.M))
for key, text in TEXT.items():
    for ac in set(re.findall(r"\bAC-\d{2}\b", text)):
        if ac not in ac_def:
            fail(f"{DOCS[key]}: undefined {ac}")

# 7. Baseline classification: TEST-MATRIX 5.6 summary and ACCEPTANCE G0-3 list vs per-row class.
def ids_in(cell):
    return set(re.findall(ID_RE, cell))

summary = section(TEXT["test"], "### 5.6")
groups = {
    "RED-B runtime-confirmed": {t for t, (k, b) in row_class.items() if k == "RED-B" and b == "runtime-confirmed"},
    "RED-B source-predicted": {t for t, (k, b) in row_class.items() if k == "RED-B" and b == "source-predicted"},
    "GUARD": {t for t, (k, _) in row_class.items() if k == "GUARD"},
    "GUARD+RED-I": {t for t, (k, _) in row_class.items() if k == "GUARD+RED-I"},
    "N/A": {t for t, (k, _) in row_class.items() if k == "N/A"},
}
for name, ids in groups.items():
    m = re.search(r"^\| " + re.escape(name) + r" \| (\d+) \| ([^|]+) \|", summary, re.M)
    if not m:
        fail(f"TEST-MATRIX 5.6: no row {name}")
        continue
    if int(m.group(1)) != len(ids) or ids_in(m.group(2)) != ids:
        fail(f"TEST-MATRIX 5.6 {name}: listed {sorted(ids_in(m.group(2)))} vs rows {sorted(ids)}")
g03 = section(TEXT["acc"], "## 1.")
acc_map = {
    "RED-B runtime-confirmed tái hiện": groups["RED-B runtime-confirmed"],
    "RED-B source-predicted tái hiện": groups["RED-B source-predicted"],
    "GUARD PASS": groups["GUARD"],
    "GUARD+RED-I: phần GUARD PASS": groups["GUARD+RED-I"],
    "N/A": groups["N/A"],
}
for name, ids in acc_map.items():
    m = re.search(r"^\| " + re.escape(name) + r" \| ([^|]+) \|", g03, re.M)
    if not m or ids_in(m.group(1)) != ids:
        fail(f"ACCEPTANCE G0-3 '{name}' does not match TEST-MATRIX rows {sorted(ids)}")

# 8. Status guards.
for key, text in TEXT.items():
    for bad in (r"G-03[^\n|]{0,40}\bCLOSED\b", r"L157[^\n|]{0,40}runtime-confirmed(?! cho tới)"):
        for m in re.finditer(bad, text):
            if "không" not in text[max(0, m.start() - 60):m.end()]:
                fail(f"{DOCS[key]}: suspicious status claim: {m.group(0)!r}")

# 9. Decisions: D-1..D-9 status identical in spec section 10 and README.
def decisions(text):
    out = {}
    for m in re.finditer(r"^\| (D-\d) \| ([^\n]*)$", text, re.M):
        cells = [c.strip() for c in m.group(2).split("|") if c.strip()]
        out[m.group(1)] = "OPEN" if any("OPEN" in c for c in cells[-1:]) else "accepted"
    return out

ds, dr = decisions(section(TEXT["spec"], "## 10.")), decisions(TEXT["readme"])
if set(ds) != {f"D-{i}" for i in range(1, 10)}:
    fail(f"spec decisions {sorted(ds)} != D-1..D-9")
if ds != dr:
    fail(f"decision status differs: spec {ds} vs README {dr}")

# 10. Rev 03 blocker RC-NS / RC-CE: both outer-catch branches are specified and tested.
def test_row(tid):
    m = re.search(r"^\| \d+ \| RV04-" + re.escape(tid) + r" \|.*$", TEXT["test"], re.M)
    return [c.strip() for c in m.group(0).strip().strip("|").split("|")] if m else None

for tid, receive, must in (("SC-07a", "**0**", ("NotStarted", "Held", "Unresolved")),
                           ("SC-07b", "1", ("Succeeded", "OwnerCompleted", "`$null`"))):
    cells = test_row(tid)
    if not cells:
        fail(f"TEST-MATRIX: no row {tid}")
        continue
    if cells[-2] != receive:
        fail(f"{tid}: Receive column {cells[-2]!r} != {receive!r}")
    for word in must:
        if word not in cells[-1]:
            fail(f"{tid}: expected-after-fix lacks {word!r}")
sketch = "\n".join(re.findall(r"^```[a-z]*\n(.*?)^```", section(TEXT["spec"], "## 6."), re.M | re.S))  # code blocks only
if "$phase -in" in sketch:
    fail("spec §6: outer catch still branches on $phase")
for needle in ("$state.Job=$null;$detached=$true", "$s.ReceiveCount -eq 0", "if ReceiveCount -eq 0:"):
    if needle not in sketch:
        fail(f"spec §6: missing {needle!r}")
lines = [l.strip() for l in sketch.splitlines() if l.strip()]
idx = [i for i, l in enumerate(lines) if l.startswith("$r = @(Receive-DeployWork $job)")]
if len(idx) != 1 or not lines[idx[0] - 1].startswith("ReceiveCount = 1"):
    fail("spec §6: ReceiveCount = 1 is not the statement immediately before the single Receive call")
for rq in ("RQ-14", "RQ-15", "RQ-17", "RQ-18"):
    m = re.search(r"^\| " + rq + r" \| ([^|]+) \|", trace, re.M)
    if not m or not {"SC-07a", "SC-07b"} <= set(re.findall(ID_RE, m.group(1))):
        fail(f"{rq}: trace does not cover both SC-07a and SC-07b")

for f in findings:
    print("FINDING:", f)
print("findings:", len(findings))
sys.exit(1 if findings else 0)
