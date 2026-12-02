"""Generate R5 ledgers from pinned Git blobs without executing product code.

R5 changes against R4 (Architect directive LAN-01 / RV01-B00-R5, F-01/F-02/G-03/O-01):
- the shared-view rule for Set-DeployDefaultsView (Defaults.UI.ps1 L13-26) is
  evaluated before the Apps exception, so L15-19 incl. Test-DeployDefaultAppChoice
  are CORE_DEPENDENCY;
- F-02: callers of the Defaults Apps helpers come from the PowerShell AST of every baseline
  .ps1 (Extract-Callers.ps1), production/test from the CI-checked manifest Source-Roles.tsv
  (never from file names), dynamic/alias/string sites from a reviewed table (Caller-Review.tsv).
  The Open-DeployDefaultAppSettings body is OUT_OF_SCOPE only with verdict PROVEN_APPS_ONLY;
  BLOCKER/UNVERIFIED stops the run after AppsCallSites.tsv is written (callers.py);
- R6 (Architect review 6144982851, F-02 return): non-literal worker code is an UNVERIFIED site, script
  invocation is a visibility edge, paths resolve only from fully understood forms, reviewed dynamic
  loads/invocations name their target, and code built from strings is listed wherever it occurs;
- R7 (Architect review 6145843895, F-02 return): a script-invoke review names an existing baseline .ps1;
  '-' (not a script) is accepted only for a dynamic-invocation whose operand names no .ps1 (callers.py);
- invariants fail the run if Candidates contradict SharedViewEdges, Scope, the Apps
  exclusion or the decision table in Dependency-Boundary-Matrix.md (F-01 consistency);
- the L150 Cleanup error path records the source anchors for G-03;
- O-01: top-level window setup at L132/L184/L185/L190 is CORE, the Apps
  click-handler bodies on those lines stay OUT_OF_SCOPE.
The R3 scanner and the R3 historical reviews are reused unchanged.
"""

import argparse
from collections import Counter, defaultdict
import csv
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import callers  # noqa: E402  (R5 F-02 classification, pure Python)
R3 = HERE.with_name("LAN-01-RV01-B00-R3")
BASE = "47e60088296aad8634c5867e7dbd0b516169dad6"
GROUPS = {"CORE_DEPENDENCY", "BOOTSTRAP_DEPENDENCY", "CONTRACT_DEPENDENCY", "OUT_OF_SCOPE"}
KEY = ("file", "line", "column", "kind", "context", "callee")


def read(path):
    with path.open(encoding="utf-8", newline="") as stream:
        return list(csv.DictReader(stream, delimiter="\t"))


def load_r3():
    sys.dont_write_bytecode = True
    spec = importlib.util.spec_from_file_location("lan_r3", R3 / "audit.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    if module.BASE != BASE:
        raise ValueError("R3 and R5 audit baselines disagree")
    return module


def site(row):
    return tuple(str(row[key]) for key in KEY)


def load_scope(engine):
    scope = {}
    for row in read(HERE / "Scope-Inventory.tsv"):
        path, blob, method, boundary, reason = (row[k] for k in
            ("file", "blob", "method", "boundary", "rationale"))
        if path in scope or boundary not in GROUPS or not reason:
            raise ValueError(f"Invalid or duplicate scope entry: {path}")
        if method not in {"AST", "NATIVE", "BOUNDARY", "RUNTIME"}:
            raise ValueError(f"Invalid scope method: {path}: {method}")
        if method == "RUNTIME":
            if blob or not path.startswith(("host:", "release:")):
                raise ValueError(f"Invalid runtime entry: {path}")
        elif engine.git("rev-parse", f"{BASE}:{path}").decode().strip() != blob:
            raise ValueError(f"Baseline blob mismatch: {path}")
        scope[path] = row
    historical = {row["file"] for row in read(R3 / "Scope.tsv")}
    if not historical.issubset(scope):
        raise ValueError(f"Historical paths require a disposition: {historical - set(scope)}")
    return scope


UI = "App/Defaults.UI.ps1"
CORE_FILE = "App/Defaults.Core.ps1"
# Set-DeployDefaultsView render loop shared by every mode (F-01, Founder-approved R5 decision).
SHARED_VIEW = range(13, 27)
# Apps-only sites in shared Defaults UI code. L15-19 left this set in R5 (F-01).
APPS_ONLY_UI = {70, 72, 126, 132, 138, 163, 184, 185, 190, *range(164, 172)}
# O-01 (Architect decision): window construction / mode setup on these lines runs in every
# mode, so top-level sites are CORE; the Apps click-handler bodies (scriptblock:<line>) stay OUT_OF_SCOPE.
SHARED_SETUP = {132, 184, 185, 190}
# Function whose body is Apps-only once its production callers are verified (F-02).
APPS_ONLY_FUNCTION = "Open-DeployDefaultAppSettings"
APPS_HELPERS = ("Open-DeployDefaultAppSettings", "Test-DeployDefaultAppChoice",
                "Get-DeployRegisteredDefaultApps", "Get-DeployAssociationLabel",
                "Get-DeployCurrentAssociation")


def architecture(row, scope, reviewed):
    file, line = row["file"], row["line"]
    if reviewed:
        return reviewed["boundary"], reviewed["rationale"]
    if file == UI and row["callee"] == "Update-DeployCleanupProgressView":
        if line == 150:
            return "CORE_DEPENDENCY", "Pre-Receive progress render outside the timer try/finally."
        if line == 157:
            return "CORE_DEPENDENCY", "Post-Receive progress render inside the timer try."
    # Shared-view rule first: collapsed Apps controls do not stop this code from running.
    if file == UI and (line in SHARED_VIEW or line in {154, 155}):
        return "CORE_DEPENDENCY", "Shared timer snapshot rendering also runs in Printer/Cleanup with Apps controls collapsed."
    if file == UI and line in SHARED_SETUP and not row["context"]:
        return "CORE_DEPENDENCY", "Shared window construction or mode setup runs in Printer/Cleanup; the Apps handler body is excluded separately (O-01)."
    if file == UI and (line in APPS_ONLY_UI or row["callee"] == APPS_ONLY_FUNCTION):
        return "OUT_OF_SCOPE", "Apps business logic inside a shared UI/worker."
    if file == CORE_FILE and row["caller"] == APPS_ONLY_FUNCTION:
        return "OUT_OF_SCOPE", "Apps-only function body; sole production caller is the Browser/Pdf worker branch (AppsCallSites.tsv)."
    if row["category"] == "OUT_OF_SCOPE":
        raise ValueError(f"Unreviewed AST exclusion: {site(row)}")
    if file == "App/Network.Sync.ps1" and (
        30 <= line <= 56 or 81 <= line <= 91 or 185 <= line <= 192
        or row["caller"] == "Get-DeployNetworkElevatedCommand"
    ):
        return "CONTRACT_DEPENDENCY", "Manifest validation, launch handoff, or elevated dispatch."
    if file == "App/Wpf.Runtime.ps1" and 218 <= line <= 233:
        return "BOOTSTRAP_DEPENDENCY", "WPF loader, assembly, resource or disposal."
    if file == "App/TechMaster-Deploy.ps1" and (line <= 51 or 449 <= line <= 473):
        return "BOOTSTRAP_DEPENDENCY", "Shared shell startup or lifecycle."
    if "Start-Process" == row["callee"] or row["category"] in {"WINDOWS_CMDLET", "NATIVE_API"}:
        return "CONTRACT_DEPENDENCY", "Host process, Windows cmdlet or native API boundary."
    if row["kind"] == "dot-source" or "Import-DeployWindow" == row["callee"]:
        return scope[file]["boundary"], "Import or resource handoff. See boundary matrix."
    return ("CORE_DEPENDENCY" if scope[file]["boundary"] == "BOOTSTRAP_DEPENDENCY"
            else scope[file]["boundary"]), "In-scope site or lexical supporting operation."


def matrix_section(row):
    """Map each candidate to the boundary or evidence section that governs it."""
    if row["boundary"] == "N/A":
        return "structural-records"
    if row["boundary"] == "OUT_OF_SCOPE":
        return "exclusions"
    if row["boundary"] == "BOOTSTRAP_DEPENDENCY":
        return "bootstrap"
    if row["category"] in {"WINDOWS_CMDLET", "NATIVE_API"}:
        return "windows-and-native"
    if row["boundary"] == "CONTRACT_DEPENDENCY":
        return "contracts"
    if row["file"] in {"App/Defaults.UI.ps1", "App/Defaults.Core.ps1"} or (
        row["file"] == "App/TechMaster-Deploy.ps1" and row["line"] in {17, 119, 120}
    ):
        return "printer-defaults"
    return "existing-core-flows"


def source_lines(engine, scope, path):
    return engine.git("cat-file", "blob", scope[path]["blob"]).decode("utf-8-sig").splitlines()


def require_anchors(path, source, anchors):
    for line, fragment in anchors.items():
        if fragment not in source[line - 1]:
            raise ValueError(f"Evidence anchor changed: {path}:{line}")


def baseline_scripts(engine):
    """Every .ps1 blob in the audit baseline tree (the caller search space for F-02)."""
    tree = {}
    for line in engine.git("ls-tree", "-r", BASE).decode("utf-8").splitlines():
        meta, path = line.split("\t", 1)
        if path.endswith(".ps1"):
            tree[path] = meta.split()[2]
    return tree


def extract_callers(engine, tree, pwsh, extractor=None):
    """Run Extract-Callers.ps1 (PowerShell AST + tokens) over materialized baseline blobs."""
    with tempfile.TemporaryDirectory(prefix="lan-r5-callers-") as directory:
        root = Path(directory) / "tree"
        for path, blob in tree.items():
            item = root / path
            item.parent.mkdir(parents=True, exist_ok=True)
            item.write_bytes(engine.git("cat-file", "blob", blob))
        return run_extractor(root, pwsh, directory, extractor)


def run_extractor(root, pwsh, scratch, extractor=None):
    env = os.environ.copy()
    for setting in ("XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"):
        env[setting] = str(Path(scratch) / setting)
    env["POWERSHELL_TELEMETRY_OPTOUT"] = "1"
    output = subprocess.check_output([
        pwsh, "-NoLogo", "-NoProfile", "-NonInteractive", "-File",
        str(extractor or HERE / "Extract-Callers.ps1"), "-Root", str(root), "-Helper", ",".join(APPS_HELPERS),
    ], env=env)
    records = json.loads(output)
    for record in records:
        record["line"], record["column"] = int(record["line"]), int(record["column"])
        for key in ("caller", "context", "helper", "operand", "text"):
            record[key] = record.get(key) or ""
    return sorted(records, key=lambda r: (r["file"], r["line"], r["column"], r["kind"], r["helper"]))


def apps_call_sites(engine, scope, candidates, pwsh):
    """F-02: AST caller inventory for the Defaults Apps helpers over the whole baseline tree."""
    ui = source_lines(engine, scope, UI)
    require_anchors(UI, ui, {
        67: "[ValidateSet('Inspect','Printer','Browser','Pdf','Cleanup')][string]$Action",
        95: "$state.Job=Start-DeployWork @'",
        100: "if($action -ne 'Inspect'){",
        103: "elseif($action -eq 'Cleanup'){Remove-DeployOfflinePrinters",
        132: "$Window.FindName('DefaultsSettings').Visibility=if($Mode -ceq 'Apps')",
        184: "$window.FindName('OpenBrowser').Add_Click(",
        185: "$window.FindName('OpenPdf').Add_Click(",
        190: "$window.FindName('DefaultsSettings').Add_Click({Start-Process 'ms-settings:defaultapps'",
    })
    if "}else{Open-DeployDefaultAppSettings $app $action $log}" not in ui[102]:
        raise ValueError("Open-DeployDefaultAppSettings is no longer the final else branch at Defaults.UI.ps1:103")
    if sum("Start-DeployDefaultsTask ([Windows.Window]::GetWindow($sender)) 'Browser'" in text
           or "Start-DeployDefaultsTask ([Windows.Window]::GetWindow($sender)) 'Pdf'" in text
           for text in ui) != 2:
        raise ValueError("Browser/Pdf task triggers changed; re-verify the Apps-only branch")

    tree = baseline_scripts(engine)
    workflow = engine.git("show", f"{BASE}:{callers.WORKFLOW}").decode("utf-8-sig")
    roles, support = callers.load_roles(read(HERE / "Source-Roles.tsv"), tree, workflow)
    records = extract_callers(engine, tree, pwsh)
    reviews = callers.load_reviews(read(HERE / "Caller-Review.tsv"), tree)
    edges, _ = callers.load_graph(records, engine.LATE_IMPORTS, tree, roles, reviews)
    for path in support:  # test-support files must be loaded by tests only
        loaders = {source for kind in ("load", "invoke") for source, targets in edges[kind].items() if path in targets}
        if not loaders or any(roles[source] != "TEST" for source in loaders):
            raise ValueError(f"test-support role not proven by the load graph: {path}")
    boundaries = {(row["file"], row["line"], row["callee"]): row["boundary"] for row in candidates
                  if row["kind"] in {"command", "invoke", "dot-source"}}
    rows, verdict = callers.classify(
        records, roles, tree, APPS_HELPERS, APPS_ONLY_FUNCTION, {(UI, 103)}, engine.LATE_IMPORTS,
        reviews, boundaries)

    # Two independent AST passes must agree on helper calls inside the B00 AST scope.
    ast_files = {path for path, row in scope.items() if row["method"] == "AST"}
    from_candidates = {(row["file"], row["line"], row["callee"]) for row in candidates
                       if row["kind"] in {"command", "invoke", "dot-source"} and row["callee"] in APPS_HELPERS}
    from_callers = {(row["file"], row["line"], row["helper"]) for row in rows
                    if row["syntax"] in callers.CALL_KINDS and row["file"] in ast_files}
    if from_candidates != from_callers:
        raise ValueError(f"Caller inventory disagrees with Candidates: {sorted(from_candidates ^ from_callers)}")
    for row in rows:
        if (row["classification"] in {"PRODUCTION_CALLER", "APPS_BRANCH_CALLER"} and row["file"] in ast_files
                and row["boundary"] == "NOT_IN_B00_SCOPE"):
            raise ValueError(f"Production call site missing from Candidates: {row['file']}:{row['line']}")
    apps = [row for row in rows if row["classification"] == "APPS_BRANCH_CALLER"]
    if verdict == "PROVEN_APPS_ONLY" and any(row["context"] != "worker:95" for row in apps):
        raise ValueError("Apps branch caller is not inside the Defaults worker literal at L95")
    return rows, verdict


def check_invariants(candidates):
    """Fail if the R4 classification errors (F-01/F-02) or the O-01 split recur."""
    for row in candidates:
        if row["boundary"] == "N/A":
            continue
        if row["file"] == UI and row["line"] in SHARED_VIEW and row["boundary"] != "CORE_DEPENDENCY":
            raise ValueError(f"F-01 recurrence: shared-view site not CORE: {site(row)}")
        if row["file"] == UI and row["line"] in SHARED_SETUP:
            expected = "OUT_OF_SCOPE" if row["context"] else "CORE_DEPENDENCY"
            if row["boundary"] != expected:
                raise ValueError(f"O-01 recurrence: {site(row)} is {row['boundary']}, expected {expected}")
        if row["file"] == CORE_FILE and row["caller"] == APPS_ONLY_FUNCTION and row["boundary"] != "OUT_OF_SCOPE":
            raise ValueError(f"F-02 recurrence: Apps-only body site not OUT_OF_SCOPE: {site(row)}")
        if row["file"] == UI and row["callee"] == APPS_ONLY_FUNCTION and row["boundary"] != "OUT_OF_SCOPE":
            raise ValueError(f"F-02 recurrence: Apps-only call site not OUT_OF_SCOPE: {site(row)}")


# F-01 / O-01 decisions as data. One source drives the Candidates check and the matrix check, so
# Scope, Candidates, SharedViewEdges and Dependency-Boundary-Matrix.md cannot drift apart again.
# expect: exact boundary, or "IN_SCOPE" (any group except OUT_OF_SCOPE: contract/native sites stay in scope).
DECISIONS = (
    ("`Defaults.UI.ps1` L13–26 (gồm L15–19)", "CORE_DEPENDENCY", "CORE_DEPENDENCY", None,
     lambda r: r["file"] == UI and 13 <= r["line"] <= 26),
    ("`Test-DeployDefaultAppChoice` site L168", "OUT_OF_SCOPE", "OUT_OF_SCOPE", 1,
     lambda r: r["file"] == UI and r["line"] == 168 and r["callee"] == "Test-DeployDefaultAppChoice"),
    ("`Open-DeployDefaultAppSettings` thân L95–106 và call site UI L103", "OUT_OF_SCOPE", "OUT_OF_SCOPE", 9,
     lambda r: (r["file"] == CORE_FILE and r["caller"] == APPS_ONLY_FUNCTION)
     or (r["file"] == UI and r["callee"] == APPS_ONLY_FUNCTION)),
    ("`Get-DeployRegisteredDefaultApps` thân L29–61", "CORE_DEPENDENCY", "IN_SCOPE", None,
     lambda r: r["file"] == CORE_FILE and 29 <= r["line"] <= 61),
    ("`Get-DeployCurrentAssociation` L63–66, `Get-DeployAssociationLabel` L80–86", "CORE_DEPENDENCY", "IN_SCOPE", None,
     lambda r: r["file"] == CORE_FILE and (63 <= r["line"] <= 66 or 80 <= r["line"] <= 86)),
    ("L132 `$Window::FindName` (`DefaultsSettings`.Visibility)", "CORE_DEPENDENCY", "CORE_DEPENDENCY", 1,
     lambda r: r["file"] == UI and r["line"] == 132 and not r["context"]),
    ("L184, L185, L190 `$window::FindName` và `…::Add_Click` (6 site)", "CORE_DEPENDENCY", "CORE_DEPENDENCY", 6,
     lambda r: r["file"] == UI and r["line"] in {184, 185, 190} and not r["context"]),
    ("`scriptblock:184/185`: `Start-DeployDefaultsTask` … `'Browser'`/`'Pdf'`, `[Windows.Window]::GetWindow` (4 site)",
     "OUT_OF_SCOPE", "OUT_OF_SCOPE", 4,
     lambda r: r["file"] == UI and r["context"] in {"scriptblock:184", "scriptblock:185"}),
    ("`scriptblock:190`: `Start-Process 'ms-settings:defaultapps'` (1 site)", "OUT_OF_SCOPE", "OUT_OF_SCOPE", 1,
     lambda r: r["file"] == UI and r["context"] == "scriptblock:190"),
)


def line_set(spec):
    lines = set()
    for part in str(spec).split(","):
        start, _, end = part.partition("-")
        lines.update(range(int(start), int(end or start) + 1))
    return lines


def check_consistency(scope, candidates, shared, matrix_text):
    """F-01: Scope, Candidates, SharedViewEdges and the Boundary Matrix must state the same boundary."""
    mapped = [row for row in candidates if row["boundary"] != "N/A"]
    for label, written, expect, count, select in DECISIONS:
        rows = [row for row in mapped if select(row)]
        if not rows or (count is not None and len(rows) != count):
            raise ValueError(f"Decision selects {len(rows)} sites, expected {count or '>0'}: {label}")
        wrong = [site(row) for row in rows if (row["boundary"] == "OUT_OF_SCOPE") == (expect != "OUT_OF_SCOPE")
                 or (expect not in {"IN_SCOPE", "OUT_OF_SCOPE"} and row["boundary"] != expect)]
        if wrong:
            raise ValueError(f"Candidates contradict decision '{label}': {wrong[:3]}")
        if f"| {label} | {written} |" not in matrix_text:
            raise ValueError(f"Dependency-Boundary-Matrix.md does not state decision: | {label} | {written} |")
    for edge in shared:
        if edge["blob"] != scope[edge["file"]]["blob"] or scope[edge["file"]]["boundary"] != edge["boundary"]:
            raise ValueError(f"SharedViewEdges and Scope disagree for {edge['file']}:{edge['lines']}")
        lines = line_set(edge["lines"])
        wrong = [site(row) for row in mapped if row["file"] == edge["file"] and row["line"] in lines
                 and row["boundary"] != edge["boundary"]]
        if wrong:
            raise ValueError(f"Candidates contradict SharedViewEdges {edge['lines']}: {wrong[:3]}")


def shared_view_edges(engine, scope, candidates):
    """Record adjacent calls, property writes, and error flow absent from the command AST."""
    path = "App/Defaults.UI.ps1"
    blob = scope[path]["blob"]
    source = engine.git("cat-file", "blob", blob).decode("utf-8-sig").splitlines()
    anchors = {
        13: "foreach($kind in 'Browser','Pdf')",
        16: "$control.ItemsSource=$apps",
        20: "$control.SelectedItem=$pick",
        21: "$Window.FindName('Open'+$kind).IsEnabled",
        23: "BrowserCurrent",
        24: "PdfCurrent",
        110: "Snapshot=(Get-DeployDefaultsSnapshot)",
        131: "else{'Collapsed'}",
        150: "if($state.Progress){Update-DeployCleanupProgressView $view}",
        151: "if(-not $job.Async.IsCompleted){return}",
        152: "$sender.Stop();$state.Job=$null",
        153: "try{",
        157: "Update-DeployCleanupProgressView $view",
        176: "}catch{",
        177: "$_.Exception.GetBaseException().Message",
    }
    for line, fragment in anchors.items():
        if fragment not in source[line - 1]:
            raise ValueError(f"Shared-view evidence anchor changed: {path}:{line}")
    for line, callee in (
        (150, "Update-DeployCleanupProgressView"), (154, "Receive-DeployWork"),
        (155, "Set-DeployDefaultsView"), (157, "Update-DeployCleanupProgressView"),
    ):
        if not any(row["file"] == path and row["line"] == line and row["callee"] == callee
                   and row["boundary"] == "CORE_DEPENDENCY" for row in candidates):
            raise ValueError(f"Shared-view call missing: {path}:{line} {callee}")

    shell_path = "App/TechMaster-Deploy.ps1"
    shell_blob = scope[shell_path]["blob"]
    shell = engine.git("cat-file", "blob", shell_blob).decode("utf-8-sig").splitlines()
    for line, fragment in {
        458: "if (-not $ValidateOnly)",
        459: "$form.Dispatcher.Add_UnhandledException",
        461: "$event.Handled = $true",
        463: "Show-DeployMessage $event.Exception.GetBaseException().Message",
    }.items():
        if fragment not in shell[line - 1]:
            raise ValueError(f"Dispatcher evidence anchor changed: {shell_path}:{line}")

    # G-03 anchors: timer start/stop, Closing guard, Closed handler and worker disposal.
    require_anchors(path, source, {
        112: "$state.Timer.Start()",
        148: "$view=$sender.Tag;$state=$view.Tag;$job=$state.Job",
        194: "$window.Add_Closing({param($sender,$event)if($sender.Tag.Job){$event.Cancel=$true}})",
        195: "$window.Add_Closed({param($sender,$event)$sender.Tag.Timer.Stop()",
    })
    if any("Request-DeployWorkCancel" in text for text in source):
        raise ValueError("Defaults.UI.ps1 now requests worker cancellation; re-evaluate G-03")
    runtime_path = "App/Wpf.Runtime.ps1"
    runtime_blob = scope[runtime_path]["blob"]
    runtime = source_lines(engine, scope, runtime_path)
    require_anchors(runtime_path, runtime, {
        292: "function Receive-DeployWork($work)",
        293: "if (-not $work.Async.IsCompleted)",
        300: "finally { $work.Pipeline.Dispose(); $work.Space.Dispose() }",
    })
    core_blob = scope[CORE_FILE]["blob"]

    defaults = dict(file=path, blob=blob, batch="B07",
                    boundary="CORE_DEPENDENCY", modes="Printer/Cleanup/Apps",
                    matrix_section="printer-defaults", evidence="SOURCE_VERIFIED")
    hypothesis = "SOURCE_VERIFIED control flow; runtime behaviour UNVERIFIED (hypothesis)"
    return [
        dict(defaults, lines="110,154-155", caller="Timer after Receive-DeployWork",
             callee="Set-DeployDefaultsView",
             detail="Timer takes the last worker result and passes $view and $r.Snapshot."),
        dict(defaults, lines="13-26,131", caller="Set-DeployDefaultsView",
             callee="Browser/Pdf WPF controls",
             detail=("Reads Snapshot.Apps, Associations and AppError; updates items, selection, enablement and labels even when Apps cards are collapsed. "
                     f"L15-19 select the item and call Test-DeployDefaultAppChoice ({CORE_FILE}:87, blob {core_blob}) on this shared path (R5 F-01).")),
        dict(defaults, lines="153-155,176-180", caller="Set-DeployDefaultsView",
             callee="Timer catch/finally",
             detail="Render exceptions propagate to the shared catch; status and active cleanup progress report the error, then finally re-enables controls."),
        dict(defaults, lines="146-154,180", caller="Timer before Receive-DeployWork",
             callee="Update-DeployCleanupProgressView → Dispatcher boundary", modes="Cleanup", evidence=hypothesis,
             detail=("An escaping exception at L150 bypasses the completion check, timer stop, job clear, Receive and local finally for that tick. "
                     f"If WPF delivers it to the shell handler ({shell_path}:458-465, blob {shell_blob}), "
                     "the handler marks it handled and reports it; it does not recover this Defaults job. Windows delivery and later ticks are UNVERIFIED.")),
        dict(defaults, lines="112,148-152", caller="Timer tick after an escaping L150 exception",
             callee="DispatcherTimer state", modes="Cleanup", evidence=hypothesis,
             detail=("Only L152 stops the timer started at L112, so after an escaping L150 exception the timer is not stopped by this tick and $state.Job stays set; "
                     "a later tick would re-enter L148-150. Whether WPF keeps ticking and whether L150 fails again is UNVERIFIED.")),
        dict(defaults, lines="150,152,194-195", caller="Timer tick after an escaping L150 exception",
             callee="Window Closing/Closed handlers", modes="Cleanup", evidence=hypothesis,
             detail=("L194 cancels Closing while Tag.Job is set and only L152 clears it. Source does not show another path that clears Job, "
                     "so closing depends on a later tick reaching L152; actual window state on Windows is UNVERIFIED. L195 stops the timer only after Closed.")),
        dict(defaults, lines="154", caller="Defaults timer",
             callee=f"Receive-DeployWork → Pipeline/Runspace Dispose ({runtime_path}:292-300, blob {runtime_blob})", modes="Cleanup", evidence=hypothesis,
             detail=("Defaults.UI.ps1 disposes the worker only through Receive-DeployWork finally and never calls Request-DeployWorkCancel. "
                     "If L154 is not reached, source shows no other Defaults path that disposes the pipeline/runspace; disposal or leak at runtime is UNVERIFIED.")),
    ]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pwsh", default="pwsh")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    engine = load_r3()
    scope = load_scope(engine)
    version = subprocess.check_output([args.pwsh, "--version"], text=True).strip()
    if version != "PowerShell 7.6.0":
        raise ValueError(f"Expected PowerShell 7.6.0, got {version}")

    reviews = read(HERE / "R3-Boundary-Review.tsv")
    reviewed = {site(row): row for row in reviews}
    historical_out = {site(row) for row in read(R3 / "Candidates.tsv")
                      if row["category"] == "OUT_OF_SCOPE"}
    if len(reviewed) != len(reviews) or set(reviewed) != historical_out or any(
        row["boundary"] not in GROUPS or not row["rationale"] for row in reviews
    ):
        raise ValueError("R3 OUT_OF_SCOPE review must cover every historical site exactly once")

    # R3 materializes Git blobs and parses only .ps1 files. Boundary-only modules
    # contribute provenance without accidentally scanning adjacent business logic.
    engine.LATE_IMPORTS = {**engine.LATE_IMPORTS, ("App/Defaults.UI.ps1", 98): "App/Defaults.Core.ps1"}
    blobs = {path: row["blob"] for path, row in scope.items() if row["blob"]}
    inputs = {path: row["blob"] for path, row in scope.items() if row["method"] == "AST"}
    ast = sorted(engine.read_ast(inputs, args.pwsh), key=lambda row: (
        row["file"], row["line"], row["column"], row["kind"], row["context"]))
    definitions = defaultdict(list)
    for row in ast:
        if row["kind"] == "definition":
            definitions[row["target"].lower()].append(row)

    old_by_position = {key[:-1]: value for key, value in reviewed.items()}
    seen = set()
    result = []
    for node in ast:
        row = {k: node[k] for k in ("file", "line", "column", "end", "caller", "context", "kind")}
        category, callee, locations, disposition = engine.classify(node, definitions, blobs)
        callee = " ".join(callee.split())
        row.update(callee=callee, category=category)
        previous = old_by_position.get(site(row)[:-1])
        if previous:
            if previous["callee"] != callee:
                raise ValueError(f"Historical site target changed: {site(row)}")
            seen.add(site(previous))
        boundary, rationale = architecture(row, scope, previous)
        if row["kind"] in {"definition", "catch"}:
            boundary = "N/A"
            rationale = "Structural anchor; dependency calls inside it are mapped separately."
        row.update(boundary=boundary, boundary_rationale=rationale,
                   callee_locations=locations, callee_blobs=";".join(
                       blobs[path] for location in locations.split(";")
                       if (path := location.split(":")[0]) in blobs),
                   blob=blobs[row["file"]],
                   batch="B03/B06/B07" if row["file"] == "App/Defaults.UI.ps1" else engine.batches(row["file"]),
                   disposition=disposition)
        row["matrix_section"] = matrix_section(row)
        result.append(row)
    if seen != historical_out:
        raise ValueError("One or more reviewed R3 sites are missing in R5")

    # Reuse the historical native scanner, checking its scope against the R5 catalog.
    with tempfile.TemporaryDirectory(prefix="lan-r5-native-") as tmp:
        subprocess.run([sys.executable, str(R3 / "audit.py"), "--pwsh", args.pwsh,
                        "--output", tmp], check=True, stdout=subprocess.DEVNULL)
        if {row["file"] for row in read(Path(tmp) / "Scope.tsv") if row["file"].endswith(".cs")} != {
            path for path, row in scope.items() if row["method"] == "NATIVE"
        }:
            raise ValueError("Native scanner does not cover R5 native scope")
        native = read(Path(tmp) / "NativeBindings.tsv")

    args.output.mkdir(parents=True, exist_ok=True)
    check_invariants(result)
    shared = shared_view_edges(engine, scope, result)
    check_consistency(scope, result, shared, (HERE / "Dependency-Boundary-Matrix.md").read_text(encoding="utf-8"))
    apps, verdict = apps_call_sites(engine, scope, result, args.pwsh)
    # The caller inventory is written first so a BLOCKER/UNVERIFIED run still leaves its evidence.
    engine.write_table(args.output / "AppsCallSites.tsv", callers.FIELDS, apps)
    print("F-02 caller sites:", len(apps), Counter((row["classification"], row["status"]) for row in apps))
    print("F-02 verdict:", verdict)
    if verdict != "PROVEN_APPS_ONLY":
        open_rows = [f"{row['file']}:{row['line']}:{row['column']} {row['syntax']} {row['status']}"
                     for row in apps if row["status"] != "VERIFIED"]
        raise SystemExit(f"{verdict}: {APPS_ONLY_FUNCTION} body cannot be OUT_OF_SCOPE; "
                         f"open caller sites ({len(open_rows)}): {open_rows[:20]}")
    engine.write_table(args.output / "SharedViewEdges.tsv", tuple(shared[0]), shared)
    engine.write_table(args.output / "Candidates.tsv", tuple(result[0]), result)
    engine.write_table(args.output / "NativeBindings.tsv", (*native[0], "boundary", "matrix_section"),
                       [dict(row, boundary="CONTRACT_DEPENDENCY", matrix_section="windows-and-native")
                        for row in native])
    engine.write_table(args.output / "Scope.tsv", tuple(next(iter(scope.values()))), scope.values())
    print("Scope:", Counter(row["method"] for row in scope.values()))
    print("AST:", len(result), Counter(row["kind"] for row in result))
    print("AST categories:", Counter(row["category"] for row in result))
    print("AST boundaries:", Counter(row["boundary"] for row in result))
    print("Historical exclusions:", Counter(row["boundary"] for row in reviews))
    print("Catch child records:", sum("catch:" in row["context"] for row in result))
    print("Native calls:", len(native))
    print("Shared view edges:", len(shared))


if __name__ == "__main__":
    main()
