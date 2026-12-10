#!/usr/bin/env bash
# 专为 Antigravity (Neon) 设计的完全脱离进程组后台守候脚本。
# 解决 agy 不能用 nohup ... & 否则工具步卡在 WAITING 的问题：
# 启动后立即返回，watch 退出时自动通过 paseo send 回调唤醒当前主驾会话。
#
# 用法:
#   watch-bg.sh <agent-id> [任务名] [--send <消息文件>] [--project <工作根目录>]
set -euo pipefail

usage() {
  echo "用法: watch-bg.sh <agent-id> [任务名] [--send <消息文件>] [--project <工作根目录>]" >&2
  exit 64
}

[ $# -ge 1 ] || usage
id="$1"; shift

task_name="_watch"
if [ $# -gt 0 ] && [[ "$1" != --* ]]; then
  task_name="$1"; shift
fi

send_file=""
project="${IP_PROJECT:-$PWD}"
while [ $# -gt 0 ]; do
  case "$1" in
    --send)    send_file="$2"; shift 2 ;;
    --project) project="$2"; shift 2 ;;
    *)         usage ;;
  esac
done

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
project="$(cd "$project" && pwd)"
safe_task="$(printf '%s' "$task_name" | tr -cs 'A-Za-z0-9._-' '-' | sed 's/^-*//;s/-*$//' | cut -c1-48)"
[ -n "$safe_task" ] || safe_task="_watch"

if [ -n "$send_file" ]; then
  [ -s "$send_file" ] || { echo "[FAIL] 消息文件不存在或为空: $send_file" >&2; exit 64; }
  send_file="$(cd "$(dirname "$send_file")" && pwd)/$(basename "$send_file")"
fi

log="$project/.iceray-ppt/workdirs/$safe_task/watch-${id:0:12}.log"
mkdir -p "$(dirname "$log")"

caller_id="${PASEO_AGENT_ID:-}"
paseo_home="${PASEO_HOME:-$HOME/.paseo}"

setsid -f bash -c '
  sk="$1"; target="$2"; log="$3"; caller="$4"; phome="$5"; sfile="$6"; tname="$7"
  if [ -n "$sfile" ]; then
    bash "$sk/scripts/watch.sh" "$target" --send "$sfile" >> "$log" 2>&1
  else
    bash "$sk/scripts/watch.sh" "$target" >> "$log" 2>&1
  fi
  rc=$?
  summary="$(grep "^IP_WATCH " "$log" | tail -1 || true)"
  if [ -n "$caller" ]; then
    paseo --home "$phome" send "$caller" --no-wait \
      "iceray-ppt-paseo 工人完成回调：task=$tname agent=$target rc=$rc (${summary:-见日志})。日志：$log。请验收并推进下一步。" \
      >/dev/null 2>&1 || true
  fi
' _ "$SKILL_DIR" "$id" "$log" "$caller_id" "$paseo_home" "$send_file" "$safe_task" </dev/null >/dev/null 2>&1

echo "watch-started agent=$id task=$safe_task log=$log"
