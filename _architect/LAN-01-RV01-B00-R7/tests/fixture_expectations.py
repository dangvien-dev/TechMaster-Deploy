"""Expected AST records for tests/fixtures/tree (shared by the pure-Python and the pwsh tests).

Each tuple: (file, line, kind, helper, context, caller, operand-prefix). Columns are not fixed here;
the pure-Python tests assign synthetic columns, the pwsh test compares everything else.
"""

OPEN = "Open-DeployDefaultAppSettings"
CHOICE = "Test-DeployDefaultAppChoice"

EXPECTED = [
    # Definitions and a comment/string in the defining file.
    ("lib/Core.ps1", 1, "comment", OPEN, "", "", ""),
    ("lib/Core.ps1", 2, "definition", OPEN, "", "<script>", OPEN),
    ("lib/Core.ps1", 3, "definition", CHOICE, "", "<script>", CHOICE),
    ("lib/Core.ps1", 4, "string-reference", OPEN, "", "<script>", OPEN),
    # UI: literal load, worker literal (parsed as code), inline scriptblock and dynamic forms.
    ("lib/Ui.ps1", 1, "dynamic-load", "", "", "<script>", "(Join-Path $PSScriptRoot 'Core.ps1')"),
    ("lib/Ui.ps1", 5, "dynamic-load", "", "worker:3", "Start-Task", "$core"),
    ("lib/Ui.ps1", 6, "command", OPEN, "worker:3", "Start-Task", OPEN),
    ("lib/Ui.ps1", 9, "command", CHOICE, "scriptblock:9", "<script>", CHOICE),
    ("lib/Ui.ps1", 9, "dynamic-invocation", "", "", "<script>", "{ Test-DeployDefaultAppChoice 'inline' }"),
    ("lib/Ui.ps1", 10, "dynamic-invocation", "", "", "<script>", "$handler"),
    ("lib/Ui.ps1", 11, "alias", "", "", "<script>", "Set-Alias"),
    ("lib/Ui.ps1", 11, "string-reference", OPEN, "", "<script>", OPEN),
    ("lib/Ui.ps1", 12, "dynamic-command", "", "", "<script>", "Invoke-Expression"),
    ("lib/Ui.ps1", 13, "variable-reference", OPEN, "", "<script>", "function:" + OPEN),
    # Production file whose name starts with Test- (role from the manifest, not the name).
    ("prod/Test-Prod.ps1", 1, "dynamic-load", "", "", "<script>", "(Join-Path $PSScriptRoot '..\\lib\\Core.ps1')"),
    ("prod/Test-Prod.ps1", 2, "command", OPEN, "", "<script>", OPEN),
    # CI test fixture without a Test- name.
    ("qa/fixture_helper.ps1", 1, "dynamic-load", "", "", "<script>", "(Join-Path $PSScriptRoot '..\\lib\\Core.ps1')"),
    ("qa/fixture_helper.ps1", 2, "definition", OPEN, "", "<script>", OPEN),
    ("qa/fixture_helper.ps1", 3, "command", OPEN, "", "<script>", OPEN),
    # A dynamic call in a file that never loads the helper.
    ("other/Standalone.ps1", 2, "dynamic-invocation", "", "", "<script>", "$anything"),
    # R6: script invocation edges, non-literal worker code, unresolvable paths, code from strings.
    ("lib/Ui.ps1", 14, "dynamic-invocation", "", "", "<script>", "(Join-Path $PSScriptRoot 'ScriptB.ps1')"),
    ("lib/Ui.ps1", 15, "worker-dynamic", "", "", "<script>", "$payload"),
    ("lib/Ui.ps1", 16, "dynamic-load", "", "", "<script>", "(Join-Path $directory 'Core.ps1')"),
    ("lib/Ui.ps1", 17, "script-invoke", "", "", "<script>", ".\\ScriptB.ps1"),
    ("lib/ScriptB.ps1", 1, "dynamic-invocation", "", "", "<script>", "$dyn"),
    ("other/Runner.ps1", 1, "worker-dynamic", "", "", "<script>", "('param($c) . $c' + $more)"),
    ("other/Runner.ps1", 2, "script-invoke", "", "", "<script>", ".\\Helper.ps1"),
    ("other/Runner.ps1", 3, "dynamic-member", "", "", "<script>", "[scriptblock].Create"),
]

WORKFLOW = """jobs:
  test:
    steps:
      - name: qa fixture
        run: |
          & qa/fixture_helper.ps1
"""
TREE = {path: f"blob-{index}" for index, path in enumerate(
    ["lib/Core.ps1", "lib/Ui.ps1", "prod/Test-Prod.ps1", "qa/fixture_helper.ps1", "other/Standalone.ps1",
     "lib/ScriptB.ps1", "other/Runner.ps1"])}
ROLES = [
    dict(file="lib/Core.ps1", blob=TREE["lib/Core.ps1"], role="PRODUCTION", evidence="fixture"),
    dict(file="lib/Ui.ps1", blob=TREE["lib/Ui.ps1"], role="PRODUCTION", evidence="fixture"),
    dict(file="prod/Test-Prod.ps1", blob=TREE["prod/Test-Prod.ps1"], role="PRODUCTION", evidence="fixture"),
    dict(file="qa/fixture_helper.ps1", blob=TREE["qa/fixture_helper.ps1"], role="TEST",
         evidence="windows-smoke.yml:L6 step 'qa fixture'"),
    dict(file="other/Standalone.ps1", blob=TREE["other/Standalone.ps1"], role="PRODUCTION", evidence="fixture"),
    dict(file="lib/ScriptB.ps1", blob=TREE["lib/ScriptB.ps1"], role="PRODUCTION", evidence="fixture"),
    dict(file="other/Runner.ps1", blob=TREE["other/Runner.ps1"], role="PRODUCTION", evidence="fixture"),
]
LATE_IMPORTS = {("lib/Ui.ps1", 5): "lib/Core.ps1"}
# R7: the baseline script each fixture `script-invoke` runs (what a reviewer must name as its target).
SCRIPT_TARGETS = {("lib/Ui.ps1", 17): "lib/ScriptB.ps1"}
APPS_BRANCH = {("lib/Ui.ps1", 6)}
HELPERS = (OPEN, CHOICE)


def records():
    """Synthetic extractor output equal to EXPECTED (column = order within the line)."""
    out, seen = [], {}
    for file, line, kind, helper, context, caller, operand in EXPECTED:
        column = seen[(file, line)] = seen.get((file, line), 0) + 1
        out.append(dict(file=file, line=line, column=column, caller=caller, context=context,
                        kind=kind, helper=helper, operand=operand, text=operand))
    return out
