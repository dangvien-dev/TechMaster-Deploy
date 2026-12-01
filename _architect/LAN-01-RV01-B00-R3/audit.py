"""Generate B00 dependency evidence from pinned Git blobs using PowerShell AST."""
import argparse
import collections
import csv
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

BASE = "47e60088296aad8634c5867e7dbd0b516169dad6"
HEAD = "a450ac5c5a6aa8138452cd1bf643e09124c5ebcd"
HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
INVENTORY = "_architect/LAN-01-RV01-B00-Inventory.md"

# Explicit catalogs. Unknown named commands fail generation.
WINDOWS = set("""
Get-PrintConfiguration Set-PrintConfiguration Get-PrintJob Remove-PrintJob
Remove-Printer Restart-Service Get-Printer Add-Printer Get-PrinterDriver
Add-PrinterDriver Get-PrinterPort Add-PrinterPort Get-CimInstance Invoke-CimMethod
Get-CimAssociatedInstance Get-NetConnectionProfile Set-NetConnectionProfile
Get-NetIPAddress Get-NetFirewallRule New-NetFirewallRule Remove-NetFirewallRule
Get-LocalUser New-LocalUser Set-LocalUser Get-LocalGroup Add-LocalGroupMember
Get-SmbShare New-SmbShare Remove-SmbShare Get-SmbShareAccess Get-WindowsOptionalFeature
Enable-WindowsOptionalFeature Set-CimInstance Enable-LocalUser Remove-LocalUser
Enable-NetFirewallRule Get-Service Revoke-SmbShareAccess Grant-SmbShareAccess Set-Service Start-Service
""".lower().split())
POWERSHELL = set("""
Add-Member Add-Type Compare-Object ConvertFrom-Json ConvertTo-Json
ConvertTo-SecureString Copy-Item ForEach-Object Get-ChildItem Get-Command
Get-Content Get-Date Get-FileHash Get-Item Get-ItemProperty Get-Process Join-Path
New-Item New-Object Out-Null Out-String Read-Host Remove-Item Select-Object
Set-Content Set-Item Set-Variable Sort-Object Split-Path Start-Process
Start-Sleep Stop-Process Test-Path Where-Object Write-Error Write-Host
Write-Progress
""".lower().split())
ADJACENT = set("""
Complete-MediaCreationTool Finish-ODT Format-AvDiagnostic Format-DeployOverviewText
Format-UltraViewerDiagnostic Get-AvDiagnostic Get-AvRunningScan Get-DeployBasicApps
Get-DeployConfirmationSnapshot Get-DeployLogoPreview Get-DeployOverviewSnapshot
Get-DeployVersion Get-UltraViewerDiagnostic New-DeployAvRepairWindow
New-DeployLicenseConfirmationWindow Open-WindowsOldCleanup Remove-DeployReportLogo
Request-DeployUpdateNotification Reset-DeployReportIdentity Save-DeployReportIdentity
Set-DeployOverviewBusy Set-DeployOverviewView Set-ExplorerMenuChoice Show-DeployCustomApps Show-DeployDefaults
Show-DeployUpdater Start-BasicApps Start-DeployUpdateNotifications Start-MediaCreationTool
Start-ODT Start-OfficeCleanup Start-Tool Start-WindowsSetup Stop-DeployUpdateProbe
Update-OffInfo Wait-DeployUpdaterBeforeShow
""".lower().split())
LATE_IMPORTS = {
    ("FixClone/Load-Ui.ps1", 3): "App/Wpf.Runtime.ps1",
    ("FixClone/DriverFix.ps1", 79): "FixClone/DriverFix.Engine.ps1",
    ("FixClone/DriverFix.ps1", 80): "FixClone/DriverFix.Report.ps1",
    ("App/LanAccounts.UI.ps1", 59): "App/LanAccounts.Core.ps1",
    ("App/LanConnect.UI.ps1", 33): "App/LanConnect.Core.ps1",
    ("App/LanShare.UI.ps1", 81): "App/LanShare.Core.ps1",
    ("App/NetworkRun.UI.ps1", 62): "App/NetworkRun.Core.ps1",
    ("App/PrinterConnect.UI.ps1", 81): "App/PrinterConnect.Core.ps1",
    ("App/TechMaster-Deploy.ps1", 79): "App/Overview.Core.ps1",
    ("App/TechMaster-Deploy.ps1", 171): "FixClone/UltraViewer.Diagnostics.ps1",
    ("App/TechMaster-Deploy.ps1", 227): "App/AV.Diagnostics.ps1",
    ("App/TechMaster-Deploy.ps1", 362): "BienBan/LicenseConfirmation.Core.ps1",
    ("App/TechMaster-Deploy.ps1", 425): "App/Deploy.Actions.ps1",
}
DYNAMIC = {
    "$action": "Test assertion helper invokes a supplied fixture scriptblock.",
    "$code": "Test assertion helper invokes a supplied fixture scriptblock.",
    "$progress": "Optional staging progress callback from caller; runtime callback can vary.",
    "$run": "Local ACL helper scriptblock declared at Network.Sync.ps1:133.",
    "$quote": "Local command-building quote helper at Network.Sync.ps1:194.",
    "$job.complete": "Start-UiWork stores completion scriptblock; polling invokes it with result.",
    "$script": "Report worker launches a script passed by caller; adjacent reporting flow.",
}


def git(*args):
    return subprocess.check_output(["git", "-C", str(REPO), *args])


def batches(path):
    name = Path(path).name
    for pattern, owners in (
        (r"PrinterConnect", "B01/B03/B04/B05/B06/B07"),
        (r"Pdf\.Printer|Defaults", "B03/B04/B06"),
        (r"LanShare", "B01/B02/B06/B07"),
        (r"LanAccounts|LanConnect|Network|Chay-Tu-Mang", "B02/B06/B07"),
        (r"DriverFix|Load-Ui", "B05/B06/B07"),
        (r"Windows\.Tools", "B03/B04/B06"),
    ):
        if re.search(pattern, name):
            return owners
    return "B07"


def load_scope():
    text = git("show", f"{HEAD}:{INVENTORY}").decode()
    scope = {}
    for line in text.splitlines():
        sha = re.search(r"`([a-f0-9]{40})`", line)
        path = re.match(r"(?:### |\| )\[([^\]]+)\]|- (\S+) · blob", line)
        if sha and path:
            name = path[1] or path[2]
            if git("rev-parse", f"{BASE}:{name}").decode().strip() != sha[1]:
                raise ValueError(f"Baseline blob mismatch: {name}")
            scope[name] = sha[1]
    if len(scope) != 52:
        raise ValueError(f"Expected 52 inventory entries, got {len(scope)}")
    return scope, text


def read_ast(scope, pwsh):
    with tempfile.TemporaryDirectory(prefix="lan-b00-ast-") as directory:
        root = Path(directory)
        for path, blob in scope.items():
            item = root / path
            item.parent.mkdir(parents=True, exist_ok=True)
            item.write_bytes(git("cat-file", "blob", blob))
        env = os.environ.copy()
        for setting in ("XDG_CACHE_HOME", "XDG_CONFIG_HOME", "XDG_DATA_HOME"):
            env[setting] = str(root / setting)
        env["POWERSHELL_TELEMETRY_OPTOUT"] = "1"
        return json.loads(subprocess.check_output([
            pwsh, "-NoLogo", "-NoProfile", "-NonInteractive", "-File",
            str(HERE / "Extract-Ast.ps1"), "-Root", directory,
        ], env=env))


def classify(row, definitions, scope):
    file, line, kind = (row[key] for key in ("file", "line", "kind"))
    target = row["target"] or row["operand"] or ""
    source = row["source"] or ""
    key = target.lower()
    if kind == "definition":
        return "INTERNAL", target, f"{file}:{line}", "Lexical definition; not a call."
    if kind == "catch":
        return "INTERNAL", target or "<all exceptions>", "", "Catch boundary; child calls have catch context."
    if kind in {"dot-source", "import", "using"}:
        path = LATE_IMPORTS.get((file, line))
        if not path:
            match = re.search(r"['\"]([^'\"]+\.(?:ps1|psm1|cs))['\"]", source, re.I)
            if match:
                literal = match[1].replace("\\", "/")
                path = literal if "/" in literal else str(Path(file).parent / literal)
        if path:
            if path in scope:
                return "INTERNAL", path, f"{path}:1", "Source/assembly load; conditional when guarded."
            return "OUT_OF_SCOPE", path, "", "Adjacent module outside the 52 pinned blobs."
        if "-AssemblyName" in source:
            return "EXTERNAL", source.split("-AssemblyName", 1)[1].strip(), "", "Framework assembly."
        raise ValueError(f"Unreviewed import: {file}:{line} {source}")
    if kind == "member":
        receiver = row["receiver"]
        member = f"{receiver.rstrip()}::{target}"
        match = re.fullmatch(r"\[(TechMaster\.(?:DesktopIdentity|LanAccountsNative|LanConnectNative|DefaultsNative)[\w.]*)\]", receiver)
        if match:
            wrapper = match[1]
            path = next((p for part, p in {
                "DesktopIdentity": "App/DesktopIdentity.cs", "LanAccounts": "App/LanAccounts.Native.cs",
                "LanConnect": "App/LanConnect.Native.cs", "Defaults": "App/Defaults.Native.cs",
            }.items() if part in wrapper), "")
            content = git("cat-file", "blob", scope[path]).decode("utf-8-sig")
            declaration = re.search(r"(?m)^[ \t]*(?:public|internal) static [^\n]+?\b" +
                                    re.escape(target) + r"\s*\(", content)
            location = f"{path}:{content.count(chr(10), 0, declaration.start()) + 1}" if declaration else path
            return "NATIVE_API", member, location, "Managed interop wrapper; consult native bindings."
        if target.lower() in {"addscript", "begininvoke", "endinvoke", "beginstop"} or target.startswith("$"):
            return "DYNAMIC", member, "", "Runspace or computed member dispatch; see boundary review."
        return "EXTERNAL", member, "", "Managed API or object member; runtime receiver/overload may vary."
    if kind == "invoke" and not row["target"]:
        if key not in DYNAMIC:
            raise ValueError(f"Unreviewed ampersand invocation: {file}:{line} {source}")
        return "DYNAMIC", target, "", DYNAMIC[key]

    if key == "join-path":
        literal = re.search(r"['\"]([^'\"]+\.(?:xml|json|bat))['\"]", source, re.I)
        if literal:
            path = str(Path(file).parent / literal[1].replace("\\", "/"))
            if path in scope:
                return "INTERNAL", f"Join-Path → {path}", f"{path}:1", "Literal resource candidate; actual root depends on caller."

    matches = definitions.get(key, [])
    local = [item for item in matches if item["file"] == file]
    production = [item for item in matches if not Path(item["file"]).name.startswith("Test-")]
    visible = local or production
    if visible:
        candidates = ";".join(f'{item["file"]}:{item["line"]}' for item in visible)
        note = ("Lexical name candidates; multiple definitions require runtime binding."
                if len(visible) > 1 else "Lexical name match; runtime binding can depend on scope.")
        return "INTERNAL", target, candidates, note
    if key in WINDOWS:
        return "WINDOWS_CMDLET", target, "", "Windows module or OS-specific command."
    if key in POWERSHELL:
        return "EXTERNAL", target, "", "PowerShell engine/provider command."
    if matches and Path(file).name.startswith("Test-"):
        return "INTERNAL", target, ";".join(f'{x["file"]}:{x["line"]}' for x in matches), "Fixture symbol candidates."
    if key in ADJACENT:
        return "OUT_OF_SCOPE", target, "", "Adjacent UI, updater, or deployment action outside B00 closure."
    if key in {"git", "icacls.exe"}:
        return "EXTERNAL", target, "", "Host executable boundary."
    raise ValueError(f"Unreviewed command: {file}:{line} {target!r}")


def write_table(path, fields, rows):
    with path.open("w", encoding="utf-8", newline="") as stream:
        out = csv.DictWriter(stream, fields, delimiter="\t", lineterminator="\n")
        out.writeheader()
        out.writerows(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pwsh", default="pwsh")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    scope, inventory = load_scope()
    ast = sorted(read_ast(scope, args.pwsh), key=lambda x: (
        x["file"], x["line"], x["column"], x["kind"], x["context"]))
    definitions = collections.defaultdict(list)
    for row in ast:
        if row["kind"] == "definition":
            definitions[row["target"].lower()].append(row)
    # An R2 reference is a navigation hint only. Match line + callee on the same inventory row.
    links = collections.defaultdict(list)
    for number, line in enumerate(inventory.splitlines(), 1):
        for path, start, end in re.findall(r"/blob/[a-f0-9]{40}/([^#)]+)#L(\d+)(?:-L(\d+))?", line):
            for covered in range(int(start), int(end or start) + 1):
                links[path, covered].append((number, line.lower()))
    ledger = []
    for row in ast:
        category, target, locations, reason = classify(row, definitions, scope)
        references = [
            str(number) for number, text in links[row["file"], row["line"]]
            if re.search(r"(?<![\w-])" + re.escape(target.lower()) + r"(?![\w-])", text)
        ]
        ledger.append({
            **{k: row[k] for k in ("file", "line", "column", "end", "caller", "context", "kind")},
            "callee": re.sub(r"\s+", " ", target).strip(),
            "category": category, "callee_locations": locations,
            "callee_blobs": ";".join(
                scope[path] for location in locations.split(";")
                if (path := location.split(":")[0]) in scope
            ),
            "blob": scope[row["file"]], "batch": batches(row["file"]),
            "r2_reference_lines": ";".join(dict.fromkeys(references)), "disposition": reason,
        })
    write_table(args.output / "Candidates.tsv", tuple(ledger[0]), ledger)
    native = []
    for path, blob in sorted(scope.items()):
        if not path.endswith(".cs"):
            continue
        lines = git("cat-file", "blob", blob).decode("utf-8-sig").splitlines()
        methods = {}
        owner = "<type>"
        for number, line in enumerate(lines, 1):
            method = re.match(r"\s*(?:public|private|internal)\s+(?:static\s+)?"
                              r"[\w<>,.\[\]]+\s+(\w+)\s*\(", line)
            if method:
                owner = method[1]
            methods[number] = owner
        for idx, line in enumerate(lines):
            dll = re.search(r'\[DllImport\("([^"]+)"', line)
            if not dll:
                continue
            declaration = next((item for item in lines[idx + 1:idx + 6] if " extern " in item), "")
            symbol = re.search(r"\b(\w+)\s*\(", declaration)
            if not symbol:
                raise ValueError(f"Unresolved native declaration {path}:{idx+1}")
            for call_line, call in enumerate(lines, 1):
                if " extern " not in call and re.search(r"\b" + symbol[1] + r"\s*\(", call):
                    native.append(dict(file=path, line=call_line, caller=methods[call_line], expression=call.strip(),
                                       callee=f"{dll[1]}!{symbol[1]}", declaration_line=idx+1,
                                       category="NATIVE_API", blob=blob, batch=batches(path)))
    write_table(args.output / "NativeBindings.tsv", tuple(native[0]), native)
    files = [
        dict(file=path, blob=blob, batch=batches(path), method={
            ".ps1": "AST", ".cs": "P/Invoke declaration and call scan",
            ".xml": "Manual resource/workflow boundary", ".yml": "Manual resource/workflow boundary",
            ".bat": "Manual launcher boundary", ".json": "Data profile", ".md": "Documentation",
        }[Path(path).suffix])
        for path, blob in sorted(scope.items())
    ]
    write_table(args.output / "Scope.tsv", tuple(files[0]), files)
    print("Scope:", len(scope), collections.Counter(item["method"] for item in files))
    print("AST:", len(ledger), collections.Counter(item["kind"] for item in ledger))
    print("Categories:", collections.Counter(item["category"] for item in ledger))
    print("Catch child records:", sum("catch:" in item["context"] for item in ledger))
    print("Native calls:", len(native))
    print("R2 navigation hints:", sum(bool(item["r2_reference_lines"]) for item in ledger))


if __name__ == "__main__":
    main()
