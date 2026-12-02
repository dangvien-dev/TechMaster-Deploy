#!/usr/bin/env bash
# LAN-01 / RV01-B00-R7 — independent rerun (người chạy: reviewer, KHÔNG phải Executor).
# Chạy trong Ubuntu/WSL:  bash lan-r7-rerun.sh [nhãn]      (nhãn mặc định: reviewer)
# Làm: tải + kiểm SHA PowerShell 7.6.0, clone repo riêng, checkout đúng commit R7,
#      chạy run-evidence.sh, so SHA với run-1 của Executor, ghi identity, đóng gói zip.
# Không sửa máy ngoài thư mục $WORK (mặc định ~/lan-r7). Không cần sudo, không cần đăng nhập GitHub.
set -euo pipefail
LABEL=${1:-reviewer}
WORK=${WORK:-$HOME/lan-r7}
COMMIT=ba9166ff3e5def8a0830f7214fb3ab43f2ed70c5
R3HEAD=a450ac5c5a6aa8138452cd1bf643e09124c5ebcd
BRANCH=claude/lan-01-rv01-b00-r5
URL=https://github.com/dangvien-dev/TechMaster-Deploy.git
TGZ_URL=https://github.com/PowerShell/PowerShell/releases/download/v7.6.0/powershell-7.6.0-linux-x64.tar.gz
TGZ_SHA=04517472cf57d7f9cbd93897da9bed467c73ca6063c29d7655ebc20aa1d6023f
R7=_architect/LAN-01-RV01-B00-R7

for tool in git python3 curl tar sha256sum zip; do
  command -v "$tool" >/dev/null || { echo "Thiếu $tool. Cài: sudo apt update && sudo apt install -y git python3 curl zip"; exit 1; }
done
mkdir -p "$WORK"

echo "== 1/5 PowerShell 7.6.0"
TGZ=$WORK/powershell-7.6.0-linux-x64.tar.gz; PW=$WORK/pwsh-7.6.0
[ -f "$TGZ" ] || curl -fL --retry 3 -o "$TGZ" "$TGZ_URL"
echo "$TGZ_SHA  $TGZ" | sha256sum -c -
if [ ! -x "$PW/pwsh" ]; then mkdir -p "$PW"; tar -xzf "$TGZ" -C "$PW"; chmod +x "$PW/pwsh"; fi
[ "$("$PW/pwsh" --version)" = "PowerShell 7.6.0" ] || { echo "pwsh không phải 7.6.0"; exit 1; }

echo "== 2/5 Repo tại commit R7 $COMMIT"
REPO=$WORK/repo
[ -d "$REPO/.git" ] || git clone -q "$URL" "$REPO"
cd "$REPO"
git fetch -q origin "$BRANCH" "$R3HEAD"
git checkout -q --detach "$COMMIT"
[ "$(git rev-parse HEAD)" = "$COMMIT" ] || { echo "Sai commit"; exit 1; }
rm -rf "$R7/Execution-Evidence/$LABEL"

echo "== 3/5 Chạy generator + test (vài phút)"
OUT=$WORK/out-$LABEL; rm -rf "$OUT"
set +e; bash "$R7/Execution-Evidence/run-evidence.sh" "$LABEL" "$PW/pwsh" "$OUT"; RC=$?; set -e
EV=$R7/Execution-Evidence/$LABEL

echo "== 4/5 So với run-1 của Executor"
git show "origin/$BRANCH:$R7/Execution-Evidence/run-1/ledger-sha256.txt" > "$WORK/executor-run-1-ledger-sha256.txt"
git show "origin/$BRANCH:$R7/Execution-Evidence/run-1/inputs.txt" > "$WORK/executor-run-1-inputs.txt"
L=KHÁC; diff -q "$EV/ledger-sha256.txt" "$WORK/executor-run-1-ledger-sha256.txt" >/dev/null && L=khớp
I=KHÁC; diff -q "$EV/inputs.txt" "$WORK/executor-run-1-inputs.txt" >/dev/null && I=khớp
echo "run-evidence rc=$RC · ledger-sha256: $L · inputs: $I"

echo "== 5/5 Danh tính reviewer (bạn tự nhập)"
read -rp "Họ tên: " NAME
read -rp "Vai trò [Founder / Independent Execution Rerun Operator]: " ROLE
ROLE=${ROLE:-Founder / Independent Execution Rerun Operator}
read -rp "Đã tự đọc script này trước khi chạy? (có/không): " READ_IT
cat > "$EV/reviewer-identity.txt" <<EOF
reviewer_name: $NAME
reviewer_role: $ROLE
independence: khác Executor (Claude Code); tự chạy trên máy của mình, không chỉ đọc log của Executor
tool_used: lan-r7-rerun.sh (Executor soạn, gọi run-evidence.sh tại commit R7); đã tự đọc script: $READ_IT
machine: $(hostname) ($(uname -sr))
clone_path: $REPO
command: bash $R7/Execution-Evidence/run-evidence.sh $LABEL $PW/pwsh $OUT
pwsh_source: $TGZ_URL, sha256sum khớp $TGZ_SHA, giải nén vào $PW
date_utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)
compared_with: run-1 của Executor — ledger-sha256.txt: $L; inputs.txt: $I
EOF

ZIP=$WORK/LAN-01-R7-$LABEL-$(hostname).zip; rm -f "$ZIP"
(cd "$REPO/$R7/Execution-Evidence" && zip -qr "$ZIP" "$LABEL")
(cd "$OUT" && zip -qj "$ZIP" ./*.tsv 2>/dev/null || true)
echo
echo "XONG. Gửi file này cho Claude: $ZIP"
echo "Mở thư mục này trong Windows Explorer: cd $WORK && explorer.exe ."
