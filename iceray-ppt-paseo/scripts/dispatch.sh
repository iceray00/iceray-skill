#!/usr/bin/env bash
# 经 paseo run 派一个 iceray-ppt-paseo 工人（强制走 Paseo，绝不自己起进程或走 MCP create_agent）。
# 立即返回，stdout 只输出 agent id。参考自 fable5.2-working-paseo/scripts/dispatch.sh。
#
# 用法:
#   dispatch.sh <任务ID> <deepseek|neon|fable|provider/模型> <brief文件> [--workdir <名字>] [--merge] [--project <工作根目录>] [--image <图片> ...] [额外 paseo run 参数...]
#
# 角色映射:
#   deepseek → claude / deepseek-flash      (thinking: max,  mode: bypassPermissions)
#   neon     → antigravity / gemini-4-neon  (thinking: high, mode: full-access)
#   fable    → claude / "Claude Fable 5.2"  (thinking: high, mode: bypassPermissions)
#   provider/模型 → 兼容 paseo profile 展开写法；thinking / mode 由环境变量 IP_THINKING / IP_MODE 提供
#
# 环境变量:
#   IP_THINKING  覆盖 thinking 档位
#   IP_MODE      覆盖 mode
#   IP_PROJECT   覆盖工作根目录（也可用 --project 指定）
set -euo pipefail

usage() {
  echo "用法: dispatch.sh <任务ID> <deepseek|neon|fable|provider/模型> <brief文件> [--workdir <名字>] [--merge] [--project <根目录>] [--image <图片>...] [paseo run 参数...]" >&2
  exit 64
}

[ $# -ge 3 ] || usage
task="$1"; role_arg="$2"; brief="$3"; shift 3
SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

name="$task"
merge=""
project="${IP_PROJECT:-$PWD}"
images=()
extra=()

while [ $# -gt 0 ]; do
  case "$1" in
    --workdir) name="$2"; shift 2 ;;
    --merge)   merge="--merge"; shift ;;
    --project) project="$2"; shift 2 ;;
    --image)   images+=(--image "$2"); shift 2 ;;
    *)         extra+=("$1"); shift ;;
  esac
done

case "$role_arg" in
  deepseek|flash)
    role="deepseek"
    provider="claude"
    model="deepseek-flash"
    thinking="${IP_THINKING:-max}"
    mode="${IP_MODE:-bypassPermissions}"
    ;;
  neon)
    role="neon"
    provider="antigravity"
    model="gemini-4-neon"
    thinking="${IP_THINKING:-high}"
    mode="${IP_MODE:-full-access}"
    ;;
  fable)
    role="fable"
    provider="claude"
    model="Claude Fable 5.2"
    thinking="${IP_THINKING:-high}"
    mode="${IP_MODE:-bypassPermissions}"
    ;;
  */*)
    provider="${role_arg%%/*}"
    model="${role_arg#*/}"
    role="$provider"
    thinking="${IP_THINKING:-}"
    mode="${IP_MODE:-}"
    ;;
  *)
    echo "[FAIL] 不支持的角色: $role_arg（请用 deepseek / neon / fable 或 provider/模型）" >&2
    exit 64
    ;;
esac

[ -s "$brief" ] || { echo "[FAIL] brief 文件不存在或为空: $brief" >&2; exit 64; }
brief="$(cd "$(dirname "$brief")" && pwd)/$(basename "$brief")"
project="$(cd "$project" && pwd)"

safe_name="$(printf '%s' "$name" | tr -cs 'A-Za-z0-9._-' '-' | sed 's/^-*//;s/-*$//' | cut -c1-48)"
[ -n "$safe_name" ] || safe_name="$task"

goal="$(sed -n 's/^# *//p' "$brief" | head -1)"
wd="$(IP_PROJECT="$project" bash "$SKILL_DIR/scripts/workdir.sh" ensure "$safe_name" "$task" "${goal:-$task}" $merge)"

# Fable 省钱护栏提示：如果 brief 过大发出提醒
if [ "$role" = "fable" ] || printf '%s' "$model" | grep -qi "fable"; then
  brief_bytes="$(wc -c < "$brief")"
  if [ "$brief_bytes" -gt 25600 ]; then
    echo "[warn] 派给 Fable 的 brief 达到 ${brief_bytes} 字节（>25KB），请确认已按 Context Diet 精简上下文！" >&2
  fi
fi

prompt="## 工作环境与路径约定

- 工作根目录：$project（下文的相对路径均相对此目录）
- 你的独立工作文件夹：$wd（临时脚本、草稿、日志请放这里，不要放 /tmp 或污染其他目录）
- 重要纪律：若你自行派子任务，请不要开启隐藏后台任务（如需调用 create_agent 必须显式 background:false）。

$(cat "$brief")"

opts=(
  --provider "$provider"
  --model "$model"
  --title "[PPT/$role] $safe_name"
  --label ip=worker
  --label "role=$role"
  --label "task=$task"
  --label "workdir=$safe_name"
  --cwd "$wd"
  --no-wait
  --json
)
[ -n "$thinking" ] && opts+=(--thinking "$thinking")
[ -n "$mode" ] && opts+=(--mode "$mode")

out="$(paseo run "${opts[@]}" ${images[@]+"${images[@]}"} ${extra[@]+"${extra[@]}"} -- "$prompt")"
id="$(printf '%s' "$out" | jq -r '.agentId // empty' 2>/dev/null || true)"
[ -n "$id" ] || { echo "[FAIL] paseo run 派工失败，原始输出:" >&2; printf '%s\n' "$out" >&2; exit 1; }

# Claude Code 系工人（deepseek / fable）：用 check-session.sh 校验会话独立性（防 Paseo 会话陷阱）
if [ "$provider" = "claude" ]; then
  if ! chk="$(bash "$SKILL_DIR/scripts/check-session.sh" "$id" 2>&1)"; then
    printf '%s\n' "$chk" >&2
    if printf '%s' "$chk" | grep -q '^\[FAIL\]'; then
      paseo stop "$id" >/dev/null 2>&1 || true
      echo "[FAIL] 工人 $id 与主驾或其他 agent 共用 Claude 会话，已自动停止；请勿再给它发消息" >&2
      exit 1
    fi
    echo "[warn] 未能确认工人会话是否独立，照常继续" >&2
  fi
fi

# 登记进 TASK.md 与 DISPATCH.log
IP_PROJECT="$project" bash "$SKILL_DIR/scripts/workdir.sh" log "$safe_name" \
  "工人 $id（$provider/$model，任务 $task）brief=$brief" || true
printf '%s | role=%s | model=%s/%s | agent=%s | task=%s | brief=%s\n' \
  "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$role" "$provider" "$model" "$id" "$task" "$brief" \
  >> "$wd/DISPATCH.log"

# 若调用 Fable，自动登记预算审计日志
if [ "$role" = "fable" ] || printf '%s' "$model" | grep -qi "fable"; then
  brief_bytes="$(wc -c < "$brief")"
  handoff_size="$(du -sh "$project/.iceray-ppt/fable_handoff" 2>/dev/null | awk '{print $1}' || echo 'n/a')"
  printf '%s | task=%s | agent=%s | brief_bytes=%s | handoff_size=%s | workdir=%s\n' \
    "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" "$task" "$id" "$brief_bytes" "$handoff_size" "$safe_name" \
    >> "$project/.iceray-ppt/fable_usage.log"
fi

echo "$id"
