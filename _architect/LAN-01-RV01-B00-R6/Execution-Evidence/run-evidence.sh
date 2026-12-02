#!/usr/bin/env bash
# LAN-01 / RV01-B00-R6 — one generator run with full provenance (F-03).
# Usage (from the repository root, on a clean checkout of the execution commit):
#   bash _architect/LAN-01-RV01-B00-R6/Execution-Evidence/run-evidence.sh <label> <pwsh-7.6.0> <keep-dir>
# <label>: run-1 | run-2 | reviewer   <keep-dir>: directory that keeps the five ledgers of this run.
# Writes Execution-Evidence/<label>/{environment,inputs,input-blobs,generator.txt,tests.txt,ledger-sha256}.txt
# Runs PowerShell 7.6.0 through audit.py only; never substitutes a projection or an older artifact.
set -u
label=$1; pwsh=$2; keep=$3
r6=_architect/LAN-01-RV01-B00-R6; r3=_architect/LAN-01-RV01-B00-R3
ev=$r6/Execution-Evidence/$label; base=47e60088296aad8634c5867e7dbd0b516169dad6
mkdir -p "$ev" "$keep"
# The R3 scanner reads its inventory at PR #17 head a450ac5 (squash-merged, not in main history).
if ! git cat-file -e a450ac5c5a6aa8138452cd1bf643e09124c5ebcd^{commit} 2>/dev/null; then
  echo "Missing commit a450ac5; run: git fetch origin a450ac5c5a6aa8138452cd1bf643e09124c5ebcd" >&2; exit 2
fi
dirty=$(git status --porcelain -- "$r6" "$r3" ":(exclude)$r6/Execution-Evidence") || { echo "git status failed" >&2; exit 2; }
if [ -n "$dirty" ]; then
  echo "Generator inputs differ from HEAD; run on a clean checkout of the execution commit." >&2; exit 2
fi
{
  echo "label: $label"
  echo "commit: $(git rev-parse HEAD)"
  echo "date_utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "os: $(uname -srm)"
  echo "python: $(python3 --version 2>&1)"
  echo "pwsh_path: $pwsh"
  echo "pwsh_version: $("$pwsh" --version 2>&1)"
  echo "pwsh_sha256: $(sha256sum "$pwsh" | cut -d' ' -f1)"
  echo "audit_baseline: $base"
} > "$ev/environment.txt"
(sha256sum $r6/audit.py $r6/callers.py $r6/Extract-Callers.ps1 $r6/Source-Roles.tsv $r6/Caller-Review.tsv \
  $r6/Scope-Inventory.tsv $r6/R3-Boundary-Review.tsv $r6/Boundary-Exclusions.tsv $r6/Dependency-Boundary-Matrix.md \
  $r3/audit.py $r3/Extract-Ast.ps1 $r3/Candidates.tsv $r3/Scope.tsv \
  $r6/tests/*.py $r6/tests/fixtures/tree/*/*.ps1 $r6/Execution-Evidence/run-evidence.sh) > "$ev/inputs.txt"
# Input blobs: every baseline .ps1 (F-02 search space) plus the pinned scope inventory.
git ls-tree -r "$base" | awk '$4 ~ /\.ps1$/ {print $3 "  " $4}' > "$ev/input-blobs.txt"
echo "input_blobs_sha256: $(sha256sum "$ev/input-blobs.txt" | cut -d' ' -f1)" >> "$ev/environment.txt"
command="python3 -I -B $r6/audit.py --pwsh $pwsh --output $keep"
python3 -I -B "$r6/audit.py" --pwsh "$pwsh" --output "$keep" > "$ev/generator.txt" 2>&1; code=$?
{ echo "command: $command"; echo "exit=$code"; } >> "$ev/generator.txt"
LAN_R5_PWSH="$pwsh" python3 -I -B -m unittest discover -s "$r6/tests" -v > "$ev/tests.txt" 2>&1; tcode=$?
{ echo "command: LAN_R5_PWSH=$pwsh python3 -I -B -m unittest discover -s $r6/tests -v"; echo "exit=$tcode"; } >> "$ev/tests.txt"
(cd "$keep" && for f in Scope.tsv Candidates.tsv NativeBindings.tsv SharedViewEdges.tsv AppsCallSites.tsv; do
  if [ -f "$f" ]; then sha256sum "$f"; else echo "MISSING  $f"; fi; done) > "$ev/ledger-sha256.txt"
echo "generator exit=$code tests exit=$tcode"
exit $(( code != 0 || tcode != 0 ))
