"""R5/R6/R7 F-02 caller classification over PowerShell AST records (pure functions, no I/O).

R6 (Architect review 6144982851): worker code that is not a literal is a site, script invocation is a
visibility edge, a path is resolved only from forms understood completely, and a reviewed dynamic
load/invocation names its target so the graph follows it. Code built from strings is listed wherever it is.

R7 (Architect review 6145843895): a `script-invoke` review must name an existing baseline `.ps1`; the
"not a script" target `-` is accepted only for a `dynamic-invocation`, never for a load or a script run,
and never when the operand itself names a `.ps1`. A review can no longer drop a script-invocation edge.

Input records come from Extract-Callers.ps1. File roles come from an explicit manifest
(Source-Roles.tsv) that is cross-checked against the CI workflow at the audit baseline;
file names are never used to decide whether a caller is production or test.

Fail-closed rule (Architect directive R5 §2.4): any site that could call a helper but cannot be
resolved from source is UNVERIFIED; a production caller outside the proven Apps branch is a
BLOCKER. Neither outcome may be reported as OUT_OF_SCOPE.
"""

import posixpath
import re

ROLES = {"PRODUCTION", "TEST", "TOOLING"}
CALL_KINDS = {"command", "invoke-literal", "dot-literal"}
LOAD_KINDS = {"load", "dynamic-load"}
INVOKE_KINDS = {"script-invoke", "dynamic-invocation"}
# Sites that may reach a helper without naming it in a command token.
DYNAMIC_KINDS = {"dynamic-invocation", "dynamic-command", "dynamic-member", "alias", "dynamic-load",
                 "script-invoke", "worker-dynamic"}
MENTION_KINDS = {"string-reference", "variable-reference"}
# Code from strings starts a session of its own: listed even where the helper is not visible.
CODE_KINDS = {"worker-dynamic", "dynamic-command"}
CODE_MEMBERS = {"addscript", "addcommand", "invokescript", "newscriptblock"}
EDGE_REVIEW_KINDS = LOAD_KINDS | INVOKE_KINDS
# R7: the only edge review that may name "-" (not a script: executable, scriptblock, .NET member).
NOT_A_SCRIPT_KINDS = {"dynamic-invocation"}
SCRIPT_SUFFIX = ".ps1"
REVIEW_DISPOSITIONS = {"NOT_A_CALLER", "CALLER"}
WORKFLOW = ".github/workflows/windows-smoke.yml"
CI_ENTRY = re.compile(r"^\s*&\s+(\S+\.ps1)\b")
# Only path forms understood completely resolve; anything else stays unresolved (fail-closed).
PATH_FORMS = (
    (re.compile(r"^\(\s*Join-Path\s+\$PSScriptRoot\s+(['\"])([^'\"$`()]+\.ps1)\1\s*\)$", re.I), 0),
    (re.compile(r"^\(\s*Join-Path\s+\(\s*Split-Path\s+-Parent\s+\$PSScriptRoot\s*\)\s+(['\"])([^'\"$`()]+\.ps1)\1\s*\)$", re.I), 1),
    (re.compile(r"^(\")\$PSScriptRoot[\\/]([^\"$`()]+\.ps1)\"$", re.I), 0),
)
FIELDS = ("helper", "file", "line", "column", "blob", "role", "caller", "context", "syntax",
          "classification", "status", "boundary", "operand", "note")


def ci_entries(workflow_text):
    """Map every script the CI workflow invokes (`& path.ps1`) to its workflow line."""
    entries = {}
    for number, text in enumerate(workflow_text.splitlines(), 1):
        match = CI_ENTRY.match(text)
        if match:
            entries.setdefault(match[1], number)
    return entries


def load_roles(rows, tree, workflow_text):
    """Validate the role manifest against the baseline tree and CI workflow; return {path: role}.

    tree: {path: blob} of every .ps1 file at the baseline.
    TEST requires a CI test entry (evidence `windows-smoke.yml:L<n>`) or an explicit
    `test-support:` evidence that load-graph validation confirms later. TOOLING requires a CI entry.
    PRODUCTION must not be a CI entry. Names are not consulted.
    """
    entries = ci_entries(workflow_text)
    roles, support = {}, set()
    for row in rows:
        path, blob, role, evidence = (row[key] for key in ("file", "blob", "role", "evidence"))
        if path in roles:
            raise ValueError(f"Duplicate role entry: {path}")
        if role not in ROLES or not evidence:
            raise ValueError(f"Invalid role entry: {path}: {role!r}")
        if tree.get(path) != blob:
            raise ValueError(f"Role manifest blob mismatch or unknown file: {path}")
        cited = f"windows-smoke.yml:L{entries[path]}" if path in entries else None
        if role in {"TEST", "TOOLING"} and path in entries:
            if cited not in evidence:
                raise ValueError(f"{role} entry must cite {cited}: {path}")
        elif role == "TEST" and evidence.startswith("test-support:"):
            support.add(path)
        elif role in {"TEST", "TOOLING"}:
            raise ValueError(f"{role} role without CI evidence: {path}")
        elif path in entries:
            raise ValueError(f"CI entry {path} (L{entries[path]}) is declared {role}")
        roles[path] = role
    missing = set(tree) - set(roles)
    if missing:
        raise ValueError(f"Role manifest misses baseline scripts: {sorted(missing)}")
    return roles, support


def resolve_path(record, late_imports, tree):
    """Return the script a load/invocation runs, '' for an inline scriptblock, None if not understood."""
    operand = record["operand"].strip()
    if operand.startswith("{"):
        return ""
    path = late_imports.get((record["file"], record["line"]))
    if path:
        return path
    for pattern, up in PATH_FORMS:
        match = pattern.match(operand)
        if match:
            base = posixpath.dirname(record["file"])
            for _ in range(up):
                base = posixpath.dirname(base)
            path = posixpath.normpath(posixpath.join(base, match[2].replace("\\", "/")))
            return path if path in tree else None
    return None


resolve_load = resolve_path  # R5 name, kept for callers


def edge_kind(kind):
    return "load" if kind in LOAD_KINDS else "invoke" if kind in INVOKE_KINDS else None


def load_graph(records, late_imports, tree, roles, reviews=None):
    """Load and script-invocation edges, plus production load sites whose target is unknown.

    A reviewed dynamic load/invocation contributes the edge its review names (`target`).
    """
    reviews = reviews or {}
    edges = {"load": {}, "invoke": {}, "reviewed": set()}
    unresolved = []
    for record in records:
        kind = edge_kind(record["kind"])
        if not kind:
            continue
        target = resolve_path(record, late_imports, tree)
        if target is None:
            key = (record["file"], record["line"], record["column"], record["kind"])
            review = reviews.get(key)
            if review:
                edges["reviewed"].add(key)  # the review is in use: it decides this edge
                if review["operand"] != normalize(record["operand"]):
                    raise ValueError(f"Stale caller review (operand changed): {key}")
                if review["target"] == "-" and record["kind"] not in NOT_A_SCRIPT_KINDS:
                    # R7: a load or a script run always names a script; never drop its edge.
                    raise ValueError(f"Review of {record['kind']} cannot drop its script target: {key}")
                if review["target"] != "-":
                    target = review["target"]
        if target:
            edges[kind].setdefault(record["file"], set()).add(target)
        elif target is None and kind == "load" and roles.get(record["file"]) != "TEST":
            if not reviews.get((record["file"], record["line"], record["column"], record["kind"])):
                unresolved.append(record)
    return edges, unresolved


def visible_files(edges, unresolved, definers):
    """Over-approximate the files whose session can see a helper.

    S = definers, every file that (transitively) loads a definer, and every production file with an
    unreviewed unresolved load. V = S plus everything S loads or runs as a script (a dot-sourced file
    shares the session; an invoked script runs in a child scope that inherits the caller's functions).
    Over-approximation only adds sites to review; it can never hide a caller.
    """
    if "load" not in edges:  # R5 shape: a plain load map
        edges = {"load": edges, "invoke": {}}
    edges.setdefault("invoke", {})
    reverse = {}
    for source, targets in edges["load"].items():
        for target in targets:
            reverse.setdefault(target, set()).add(source)
    seen = set(definers) | {record["file"] for record in unresolved}
    stack = list(seen)
    while stack:
        for source in reverse.get(stack.pop(), ()):
            if source not in seen:
                seen.add(source)
                stack.append(source)
    stack = list(seen)
    while stack:
        current = stack.pop()
        for target in edges["load"].get(current, set()) | edges["invoke"].get(current, set()):
            if target not in seen:
                seen.add(target)
                stack.append(target)
    return seen


def normalize(operand):
    return " ".join(str(operand).split())[:160]


def review_key(row):
    return (row["file"], int(row["line"]), int(row["column"]), row["syntax"])


def load_reviews(rows, tree=None):
    """Reviewed dynamic sites. A load/invocation review names its target (R7, Architect review 6145843895):

    - `dynamic-load`, `load` and `script-invoke` name an existing baseline `.ps1`; `-` is rejected;
    - `dynamic-invocation` names a baseline `.ps1`, or `-` once the reviewer has established that the
      operand is not a script (executable, scriptblock, .NET member); `-` is rejected when the
      operand itself names a `.ps1`;
    - no other syntax takes a target.
    A named target must be checked against the baseline tree; without the tree it is rejected.
    """
    reviews = {}
    for row in rows:
        key = review_key(row)
        if key in reviews or row["disposition"] not in REVIEW_DISPOSITIONS or not row["rationale"]:
            raise ValueError(f"Invalid or duplicate caller review: {key}")
        target = row.get("target", "")
        syntax = row["syntax"]
        if syntax in EDGE_REVIEW_KINDS:
            if not target:
                raise ValueError(f"Review of a dynamic load/invocation must name its target: {key}")
            if target == "-":
                if syntax not in NOT_A_SCRIPT_KINDS:
                    raise ValueError(f"Review of {syntax} must name its target script, not '-': {key}")
                if SCRIPT_SUFFIX in str(row.get("operand", "")).lower():
                    raise ValueError(f"Operand names a script; review must name its target, not '-': {key}")
            else:
                if not target.lower().endswith(SCRIPT_SUFFIX):
                    raise ValueError(f"Review target is not a .ps1 script: {key} -> {target}")
                if tree is None or target not in tree:
                    raise ValueError(f"Review target is not a baseline script: {key} -> {target}")
        elif target:
            raise ValueError(f"Only load/invocation reviews take a target: {key}")
        reviews[key] = row
    return reviews


def code_site(record):
    """Code built from strings: a fresh session that may load anything, so visibility does not apply."""
    if record["kind"] in CODE_KINDS:
        return True
    if record["kind"] != "dynamic-member":
        return False
    receiver, _, member = record["operand"].rpartition(".")
    member = member.lower()
    if member in CODE_MEMBERS:
        return True
    return member == "create" and (receiver.startswith("$") or re.fullmatch(
        r"\[(system\.management\.automation\.)?(scriptblock|powershell)\]", receiver.strip(), re.I) is not None)


def classify(records, roles, tree, helpers, apps_only, apps_branch, late_imports, reviews, boundaries):
    """Classify every helper mention and every potential dynamic caller.

    apps_only: the helper whose body is excluded only if its production callers are proven Apps-only.
    apps_branch: {(file, line)} production call sites proven (by source anchors) to be the Apps branch.
    boundaries: {(file, line, callee): ledger boundary} from Candidates for in-scope files.
    Returns (rows, verdict) where verdict is PROVEN_APPS_ONLY, UNVERIFIED or BLOCKER.
    """
    helpers_lower = {name.lower(): name for name in helpers}
    edges, unresolved = load_graph(records, late_imports, tree, roles, reviews)
    definers = {record["file"] for record in records
                if record["kind"] == "definition" and roles.get(record["file"]) != "TEST"}
    visible = visible_files(edges, unresolved, definers)
    used, rows = set(edges["reviewed"]), []
    for record in records:
        file, kind = record["file"], record["kind"]
        role = roles.get(file, "UNKNOWN")
        helper = helpers_lower.get(record["helper"].lower(), "") if record["helper"] else ""
        operand = record["operand"]
        if edge_kind(kind):
            target = resolve_path(record, late_imports, tree)
            if target is not None or (role == "TEST" and kind in LOAD_KINDS):
                continue  # resolved load/script run (or inline scriptblock): a graph edge, not a call site
        if not helper and kind not in DYNAMIC_KINDS and kind != "parse-error":
            continue
        if not helper and file not in visible and kind != "parse-error" and not code_site(record):
            continue  # the helper is not loaded in this file's session
        boundary = "N/A"
        key = (file, record["line"], record["column"], kind)
        review = reviews.get(key)
        if review:
            if review["operand"] != normalize(operand):
                raise ValueError(f"Stale caller review (operand changed): {key}")
            used.add(key)
        if kind == "comment":
            classification, status, note = "NOT_A_CALL", "VERIFIED", "Comment token; never executed."
        elif kind == "definition":
            classification = "TEST_DOUBLE_DEFINITION" if role == "TEST" else "DEFINITION"
            status, note = "VERIFIED", "FunctionDefinitionAst; a definition is not an invocation."
        elif kind == "parse-error":
            classification, status = ("TEST_ONLY", "VERIFIED") if role == "TEST" else ("UNPARSED", "UNVERIFIED")
            note = "Parser error: the file could not be analysed."
        elif role == "UNKNOWN":
            classification, status, note = "UNKNOWN_ROLE", "UNVERIFIED", "File has no role in Source-Roles.tsv."
        elif kind in CALL_KINDS:
            if role == "TEST":
                classification, status, note = "TEST_CALLER", "VERIFIED", "Caller in a CI test script (Source-Roles.tsv)."
            else:
                boundary = boundaries.get((file, record["line"], helper), "")
                if not boundary:
                    boundary = "NOT_IN_B00_SCOPE"
                if helper == apps_only and (file, record["line"]) in apps_branch:
                    classification, status, note = "APPS_BRANCH_CALLER", "VERIFIED", "Production call proven to be the Apps-only branch by source anchors."
                elif helper == apps_only:
                    classification, status, note = "PRODUCTION_CALLER", "BLOCKER", "Production caller outside the proven Apps branch."
                else:
                    classification, status, note = "PRODUCTION_CALLER", "VERIFIED", "Production caller of a helper that stays in scope."
        elif role == "TEST":
            classification, status, note = "TEST_ONLY", "VERIFIED", "Potential dynamic/string site in a CI test script."
        elif review and review["disposition"] == "NOT_A_CALLER":
            classification, status, note = "REVIEWED_NOT_CALLER", "VERIFIED", review["rationale"]
        elif review:
            reviewed_helper = review.get("helper", "")
            if reviewed_helper == apps_only:
                classification, status = "REVIEWED_CALLER", "BLOCKER"
            else:
                classification, status = "REVIEWED_CALLER", "VERIFIED"
            note = review["rationale"]
        else:
            classification, status = "UNRESOLVED", "UNVERIFIED"
            note = "Dynamic invocation, alias, string or variable reference not resolved from source."
        rows.append(dict(helper=helper or "*", file=file, line=record["line"], column=record["column"],
                         blob=tree.get(file, ""), role=role, caller=record["caller"], context=record["context"],
                         syntax=kind, classification=classification, status=status, boundary=boundary,
                         operand=normalize(operand), note=note))
    stale = set(reviews) - used
    if stale:
        raise ValueError(f"Caller reviews without a matching site: {sorted(stale)}")
    rows.sort(key=lambda row: (row["helper"], row["file"], row["line"], row["column"], row["syntax"]))
    return rows, verdict(rows, apps_only, apps_branch)


def verdict(rows, apps_only, apps_branch):
    """PROVEN_APPS_ONLY only if every production caller is the Apps branch and nothing relevant is open."""
    relevant = [row for row in rows if row["helper"] in {apps_only, "*"}]
    if any(row["status"] == "BLOCKER" for row in relevant):
        return "BLOCKER"
    if any(row["status"] == "UNVERIFIED" for row in relevant):
        return "UNVERIFIED"
    callers = {(row["file"], row["line"]) for row in relevant if row["classification"] == "APPS_BRANCH_CALLER"}
    return "PROVEN_APPS_ONLY" if callers and callers == set(apps_branch) else "UNVERIFIED"
