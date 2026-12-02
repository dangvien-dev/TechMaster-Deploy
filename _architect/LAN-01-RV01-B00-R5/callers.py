"""R5 F-02 caller classification over PowerShell AST records (pure functions, no I/O).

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
# Sites that may reach a helper without naming it in a command token.
DYNAMIC_KINDS = {"dynamic-invocation", "dynamic-command", "dynamic-member", "alias", "dynamic-load"}
MENTION_KINDS = {"string-reference", "variable-reference"}
REVIEW_DISPOSITIONS = {"NOT_A_CALLER", "CALLER"}
WORKFLOW = ".github/workflows/windows-smoke.yml"
CI_ENTRY = re.compile(r"^\s*&\s+(\S+\.ps1)\b")
LOAD_LITERAL = re.compile(r"['\"]([^'\"]+\.ps1)['\"]", re.I)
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


def resolve_load(record, late_imports, tree):
    """Return the loaded path for a dot-source/Import-Module record, '' for inline code, None if unknown."""
    operand = record["operand"].strip()
    if operand.startswith("{"):
        return ""
    path = late_imports.get((record["file"], record["line"]))
    if path:
        return path
    match = LOAD_LITERAL.search(operand)
    if not match:
        return None
    literal = match[1].replace("\\", "/")
    literal = re.sub(r"^\$PSScriptRoot/?", "", literal, flags=re.I)
    base = posixpath.dirname(record["file"])
    path = posixpath.normpath(posixpath.join(base, literal))
    return path if path in tree else None


def load_graph(records, late_imports, tree, roles):
    """Edges file -> loaded file, plus production load sites whose target cannot be resolved."""
    edges, unresolved = {}, []
    for record in records:
        if record["kind"] not in LOAD_KINDS:
            continue
        target = resolve_load(record, late_imports, tree)
        if target:
            edges.setdefault(record["file"], set()).add(target)
        elif target is None and roles.get(record["file"]) != "TEST":
            unresolved.append(record)
    return edges, unresolved


def visible_files(edges, unresolved, definers):
    """Over-approximate the files whose session can see a helper.

    S = definers, every file that (transitively) loads a definer, and every production file
    with an unresolved load (it might load a definer). V = S plus everything S loads.
    Over-approximation only adds sites to review; it can never hide a caller.
    """
    reverse = {}
    for source, targets in edges.items():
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
        for target in edges.get(stack.pop(), ()):
            if target not in seen:
                seen.add(target)
                stack.append(target)
    return seen


def normalize(operand):
    return " ".join(str(operand).split())[:160]


def review_key(row):
    return (row["file"], int(row["line"]), int(row["column"]), row["syntax"])


def load_reviews(rows):
    reviews = {}
    for row in rows:
        key = review_key(row)
        if key in reviews or row["disposition"] not in REVIEW_DISPOSITIONS or not row["rationale"]:
            raise ValueError(f"Invalid or duplicate caller review: {key}")
        reviews[key] = row
    return reviews


def classify(records, roles, tree, helpers, apps_only, apps_branch, late_imports, reviews, boundaries):
    """Classify every helper mention and every potential dynamic caller.

    apps_only: the helper whose body is excluded only if its production callers are proven Apps-only.
    apps_branch: {(file, line)} production call sites proven (by source anchors) to be the Apps branch.
    boundaries: {(file, line, callee): ledger boundary} from Candidates for in-scope files.
    Returns (rows, verdict) where verdict is PROVEN_APPS_ONLY, UNVERIFIED or BLOCKER.
    """
    helpers_lower = {name.lower(): name for name in helpers}
    edges, unresolved = load_graph(records, late_imports, tree, roles)
    definers = {record["file"] for record in records
                if record["kind"] == "definition" and roles.get(record["file"]) != "TEST"}
    visible = visible_files(edges, unresolved, definers)
    used, rows = set(), []
    for record in records:
        file, kind = record["file"], record["kind"]
        role = roles.get(file, "UNKNOWN")
        helper = helpers_lower.get(record["helper"].lower(), "") if record["helper"] else ""
        operand = record["operand"]
        if kind in LOAD_KINDS:
            target = resolve_load(record, late_imports, tree)
            if target is not None or role == "TEST":
                continue  # resolved load: an edge of the visibility graph, not a call site
        if kind == "dynamic-invocation" and operand.strip().startswith("{"):
            continue  # inline scriptblock: its commands are AST records of their own
        if not helper and kind not in DYNAMIC_KINDS and kind != "parse-error":
            continue
        if not helper and file not in visible and kind != "parse-error":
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
