#!/usr/bin/env bash
# 守候一个 paseo agent 直到它真正停下（自动处理 429 退避续做与流卡死打断）。
# 用法: watch.sh <agent-id> [--send <消息文件>]
# 退出码:
#   0  做完（idle，或卡死打断但已有完整汇报）
#   2  非限流错误 / 等待权限 / 会话共享
#   3  等待总超时，工人仍在运行
#   4  限流重试用尽
#   5  卡住已打断，且未发现完整汇报
set -u

usage() { echo "用法: watch.sh <agent-id> [--send <消息文件>]" >&2; exit 64; }
id="${1:-}"; [ -n "$id" ] || usage; shift
send_file=""
if [ $# -gt 0 ]; then
  { [ "$1" = "--send" ] && [ $# -eq 2 ]; } || usage
  send_file="$2"
  [ -s "$send_file" ] || { echo "消息文件不存在或为空: $send_file" >&2; exit 64; }
fi

MAX_NUDGES="${IP_MAX_NUDGES:-8}"
WAIT_TIMEOUT="${IP_WAIT_TIMEOUT:-3600}"
POLL="${IP_POLL:-300}"
STALL_SECS="${IP_STALL_SECS:-600}"
backoff="${IP_BACKOFF:-60}"
RATE_RE="${IP_RATE_RE:-(^|[^0-9])429([^0-9]|$)|too many requests|rate[ _-]?limit|overloaded|限流|请求过多}"
DONE_RE="${IP_DONE_RE:-状态[:：][[:space:]]*(完成|部分完成|受阻)}"
NUDGE='上一轮被接口错误打断了。请从中断处继续完成原任务，不要从头重做；做完后按原 brief 约定格式汇报。'

logs()      { paseo logs "$id" "$@" 2>/dev/null; }
progress()  { logs | sort -u | cksum; }
last_text() { logs --filter text --tail 1; }

check_not_shared() {
  local prov PH AG rec sid caller_sid crec
  prov="$(paseo inspect "$id" --json 2>/dev/null | jq -r '.Provider // empty' 2>/dev/null || true)"
  [ "$prov" = "claude" ] || return 0
  PH="${PASEO_HOME:-$HOME/.paseo}"
  AG="$PH/agents"
  [ -d "$AG" ] || return 0
  rec="$(ls "$AG"/*/"$id"*.json 2>/dev/null | head -1 || true)"
  [ -n "$rec" ] || return 0
  sid="$(jq -r '.persistence.sessionId // empty' "$rec" 2>/dev/null || true)"
  [ -n "$sid" ] || return 0
  caller_sid="${CLAUDE_CODE_SESSION_ID:-}"
  if [ -z "$caller_sid" ] && [ -n "${PASEO_AGENT_ID:-}" ]; then
    crec="$(ls "$AG"/*/"$PASEO_AGENT_ID"*.json 2>/dev/null | head -1 || true)"
    [ -n "$crec" ] && caller_sid="$(jq -r '.persistence.sessionId // empty' "$crec" 2>/dev/null || true)"
  fi
  if [ -n "$caller_sid" ] && [ "$sid" = "$caller_sid" ]; then
    return 1
  fi
  return 0
}

send() {
  local before i
  if ! check_not_shared; then
    msg="拒绝发送：agent $id 与主脑共用 Claude 会话"
    report 2 SHARED_SESSION
  fi
  before="$(logs | cksum)"
  paseo send "$id" --no-wait "$@" >/dev/null 2>&1 || return 1
  for i in 1 2 3 4 5 6 7 8 9 10; do
    sleep 1
    [ "$(logs | cksum)" != "$before" ] && return 0
  done
  return 0
}

report() {
  echo "IP_WATCH result=$2 agent=$id status=${status:-unknown} nudges=$nudges${3:+ note=$3}"
  if [ "${status:-}" = "error" ]; then
    echo "--- 错误"; printf '%s\n' "$msg"
    echo "--- 最近活动"; logs --tail 5
  else
    echo "--- 最近活动"
    if [ -n "${msg:-}" ]; then printf '%s\n' "$msg"; else printf '%s\n' "${res:-}"; fi
  fi
  exit "$1"
}

nudges=0; status=""; msg=""; res=""
if [ -n "$send_file" ]; then
  send --prompt-file "$send_file" || { msg="paseo send 失败"; report 2 ERROR; }
fi
start=$SECONDS; fp="$(progress)"; fp_at=$SECONDS

while :; do
  res="$(paseo wait "$id" --timeout "$POLL" --json 2>&1)"
  status="$(jq -r '.status // empty' <<<"$res" 2>/dev/null || true)"
  msg="$(jq -r '.message // empty' <<<"$res" 2>/dev/null || true)"

  case "$status" in
    idle) report 0 DONE ;;
    timeout)
      cur="$(progress)"
      if [ "$cur" != "$fp" ]; then fp="$cur"; fp_at=$SECONDS; fi
      if [ $((SECONDS - fp_at)) -ge "$STALL_SECS" ] && [ "$(logs --tail 1)" = "$(last_text)" ]; then
        paseo stop "$id" >/dev/null 2>&1
        if last_text | grep -qE "$DONE_RE"; then report 0 DONE stalled-after-report; fi
        report 5 STALLED
      fi
      [ $((SECONDS - start)) -ge "$WAIT_TIMEOUT" ] && report 3 TIMEOUT
      continue ;;
    error) ;;
    permission) report 2 PERMISSION ;;
    *) report 2 ERROR ;;
  esac

  grep -qiE "$RATE_RE" <<<"$msg" || report 2 ERROR
  [ "$nudges" -ge "$MAX_NUDGES" ] && report 4 RATE_LIMIT_EXHAUSTED

  nudges=$((nudges + 1))
  echo "[watch] 限流，第 $nudges/$MAX_NUDGES 次：等待 ${backoff}s 后催促继续" >&2
  sleep "$backoff"
  backoff=$((backoff * 2)); [ "$backoff" -gt 600 ] && backoff=600
  send "$NUDGE" || { msg="paseo send 失败"; report 2 ERROR; }
  fp="$(progress)"; fp_at=$SECONDS
done
