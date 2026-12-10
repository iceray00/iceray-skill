#!/usr/bin/env bash
# 初始化 iceray-ppt-paseo 工作区，并预检 paseo、三模型、会话状态与本地 PPT/PDF 工具链。
# 用法: init.sh [工作根目录，默认当前目录]
set -u

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$(cd "${1:-$PWD}" && pwd)" || { echo "[FAIL] 目录不存在: ${1:-}" >&2; exit 64; }
fail=0

# 1. 初始化工作目录
mkdir -p "$PROJECT/.iceray-ppt/briefs" \
         "$PROJECT/.iceray-ppt/fable_handoff" \
         "$PROJECT/.iceray-ppt/workdirs"

if [ ! -e "$PROJECT/.iceray-ppt/ledger.md" ]; then
  IP_SKILL_DIR="$SKILL_DIR" perl -pe 's/<SKILL_DIR>/$ENV{IP_SKILL_DIR}/g' \
    "$SKILL_DIR/templates/ledger.md" > "$PROJECT/.iceray-ppt/ledger.md"
fi
if [ ! -e "$PROJECT/.iceray-ppt/evidence.md" ]; then
  cp "$SKILL_DIR/templates/evidence-matrix.md" "$PROJECT/.iceray-ppt/evidence.md"
fi
touch "$PROJECT/.iceray-ppt/fable_usage.log"
echo "[ok]   工作目录已就绪: $PROJECT/.iceray-ppt"

if git -C "$PROJECT" rev-parse --git-dir >/dev/null 2>&1; then
  exclude="$(git -C "$PROJECT" rev-parse --git-path info/exclude)"
  case "$exclude" in /*) ;; *) exclude="$PROJECT/$exclude" ;; esac
  if ! grep -qxF '.iceray-ppt/' "$exclude" 2>/dev/null; then
    mkdir -p "$(dirname "$exclude")" && echo '.iceray-ppt/' >> "$exclude"
    echo "[ok]   已将 .iceray-ppt/ 加入本地 .git/info/exclude"
  fi
else
  echo "[info] 当前目录不是 git 仓库（非代码工作目录常见情况，正常继续）"
fi

existing="$(IP_PROJECT="$PROJECT" bash "$SKILL_DIR/scripts/workdir.sh" list 2>/dev/null || true)"
case "$existing" in ""|"（"*) ;; *)
  echo "[info] 已有的工人工作文件夹:"
  printf '%s\n' "$existing" | sed 's/^/         /' ;;
esac

# 2. 预检 Paseo 与三模型
if ! command -v paseo >/dev/null 2>&1; then
  echo "[FAIL] 找不到 paseo 命令"; exit 1
fi
if ! command -v jq >/dev/null 2>&1; then
  echo "[FAIL] 找不到 jq 命令"; exit 1
fi
if ! paseo status >/dev/null 2>&1; then
  echo "[FAIL] paseo daemon 不可达（请检查 paseo start）"; exit 1
fi
echo "[ok]   paseo daemon 可达"

ag_models="$(paseo provider models antigravity 2>/dev/null || true)"
claude_models="$(paseo provider models claude 2>/dev/null || true)"

chk_model() {
  local role="$1" key="$2" needle="$3" list="$4"
  if printf '%s' "$list" | grep -Fq -- "$needle"; then
    echo "[ok]   $role ($key): $needle"
  else
    echo "[warn] $role ($key) 不可用: 未在 provider 列表找到 $needle"
    [ "$key" = "fable" ] || fail=1
  fi
}

chk_model "主驾/写手" "neon"     "gemini-4-neon"    "$ag_models"
chk_model "速审/补洞" "deepseek" "deepseek-flash"   "$claude_models"
chk_model "审美精修"  "fable"    "Claude Fable 5.2" "$claude_models"

# 3. 检查主驾会话状态（防 Paseo 会话共享陷阱）
bash "$SKILL_DIR/scripts/check-session.sh" --caller || true

# 4. 预检本地 PPT / PDF / 图像工具链
echo "--- 本地 PPT/PDF 工具链 ---"
if command -v python3 >/dev/null 2>&1; then
  python3 -c '
for mod, label in [("pptx", "python-pptx"), ("PIL", "Pillow"), ("pymupdf", "PyMuPDF"), ("matplotlib", "matplotlib")]:
    try:
        __import__(mod)
        print(f"[ok]   Python {label}")
    except ImportError:
        print(f"[info] Python {label} 未安装")
'
else
  echo "[warn] 未找到 python3"
fi

for cmd in pdftoppm soffice libreoffice node npx; do
  if command -v "$cmd" >/dev/null 2>&1; then
    echo "[ok]   CLI $cmd ($(command -v "$cmd"))"
  else
    echo "[info] CLI $cmd 未安装"
  fi
done

# 5. 检查是否有遗留运行中的工人
running="$(paseo ls --label ip=worker --json 2>/dev/null | jq -r '.[] | select(.status=="running") | "\(.shortId) \(.name)"' 2>/dev/null || true)"
if [ -n "$running" ]; then
  echo "[info] 仍在运行的 iceray-ppt-paseo 工人:"
  printf '%s\n' "$running" | sed 's/^/         /'
fi

exit "$fail"
