"""Generate R4 ledgers from pinned Git blobs without executing product code."""

import argparse
from collections import Counter, defaultdict
import csv
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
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
        raise ValueError("R3 and R4 audit baselines disagree")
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


def architecture(row, scope, reviewed):
    file, line = row["file"], row["line"]
    if reviewed:
        return reviewed["boundary"], reviewed["rationale"]
    if file == "App/Defaults.UI.ps1" and (
        line in {15, 17, 18, 19, 70, 72, 126, 132, 138, 163, 184, 185, 190}
        or 164 <= line <= 171 or row["callee"] == "Open-DeployDefaultAppSettings"
    ):
        return "OUT_OF_SCOPE", "Apps business logic inside a shared UI/worker."
    if file == "App/Defaults.UI.ps1" and row["callee"] == "Update-DeployCleanupProgressView":
        if line == 150:
            return "CORE_DEPENDENCY", "Pre-Receive progress render outside the timer try/finally."
        if line == 157:
            return "CORE_DEPENDENCY", "Post-Receive progress render inside the timer try."
    if file == "App/Defaults.UI.ps1" and (
        13 <= line <= 26 or line in {154, 155}
    ):
        return "CORE_DEPENDENCY", "Shared timer snapshot rendering also runs in Printer/Cleanup with Apps controls collapsed."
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

    defaults = dict(file=path, blob=blob, batch="B07",
                    boundary="CORE_DEPENDENCY", modes="Printer/Cleanup/Apps",
                    matrix_section="printer-defaults")
    return [
        dict(defaults, lines="110,154-155", caller="Timer after Receive-DeployWork",
             callee="Set-DeployDefaultsView",
             detail="Timer takes the last worker result and passes $view and $r.Snapshot."),
        dict(defaults, lines="13-26,131", caller="Set-DeployDefaultsView",
             callee="Browser/Pdf WPF controls",
             detail="Reads Snapshot.Apps, Associations and AppError; updates items, selection, enablement and labels even when Apps cards are collapsed."),
        dict(defaults, lines="153-155,176-180", caller="Set-DeployDefaultsView",
             callee="Timer catch/finally",
             detail="Render exceptions propagate to the shared catch; status and active cleanup progress report the error, then finally re-enables controls."),
        dict(defaults, lines="146-154,180", caller="Timer before Receive-DeployWork",
             callee="Update-DeployCleanupProgressView → Dispatcher boundary", modes="Cleanup",
             detail=("An escaping exception at L150 bypasses the completion check, timer stop, job clear, Receive and local finally for that tick. "
                     f"If WPF delivers it to the shell handler ({shell_path}:458-465, blob {shell_blob}), "
                     "the handler marks it handled and reports it; it does not recover this Defaults job. Windows delivery and later ticks are UNVERIFIED.")),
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
        raise ValueError("One or more reviewed R3 sites are missing in R4")

    # Reuse the historical native scanner, checking its scope against the R4 catalog.
    with tempfile.TemporaryDirectory(prefix="lan-r4-native-") as tmp:
        subprocess.run([sys.executable, str(R3 / "audit.py"), "--pwsh", args.pwsh,
                        "--output", tmp], check=True, stdout=subprocess.DEVNULL)
        if {row["file"] for row in read(Path(tmp) / "Scope.tsv") if row["file"].endswith(".cs")} != {
            path for path, row in scope.items() if row["method"] == "NATIVE"
        }:
            raise ValueError("Native scanner does not cover R4 native scope")
        native = read(Path(tmp) / "NativeBindings.tsv")

    args.output.mkdir(parents=True, exist_ok=True)
    shared = shared_view_edges(engine, scope, result)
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
