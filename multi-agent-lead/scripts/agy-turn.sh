#!/usr/bin/env bash
# Internal helper: execute one non-interactive Google Antigravity CLI (agy) worker turn.
# Usage: agy-turn.sh <run-dir> <turn-number>
set -u

run_dir="$1"
turn="$2"
# shellcheck source=/dev/null
source "$run_dir/meta.sh"

prompt_file="$run_dir/prompt-$turn.md"
out_file="$run_dir/turn-$turn.out"
err_file="$run_dir/turn-$turn.err"
rc_file="$run_dir/turn-$turn.rc"
state_file="$run_dir/turn-$turn.state"

printf 'running\n' > "$state_file"

args=(--print --output-format json)
[ -n "${AGY_MODEL:-}" ]  && args+=(--model "$AGY_MODEL")
[ -n "${AGY_EFFORT:-}" ] && args+=(--effort "$AGY_EFFORT")
[ -n "${AGY_MODE:-}" ]   && args+=(--mode "$AGY_MODE")
if [ -s "$run_dir/conv.id" ]; then
  conv_id="$(head -1 "$run_dir/conv.id")"
  [ -n "$conv_id" ] && args+=(--resume "$conv_id")
fi
if [ "${#AGY_EXTRA[@]}" -gt 0 ]; then
  args+=("${AGY_EXTRA[@]}")
fi

cd "$AGY_PROJECT" || { echo "Project directory unreachable: $AGY_PROJECT" > "$err_file"; printf '1\n' > "$rc_file"; printf 'done\n' > "$state_file"; exit 1; }

prompt_text="$(cat "$prompt_file")"
agy "${args[@]}" "$prompt_text" > "$out_file" 2> "$err_file"
rc=$?
printf '%s\n' "$rc" > "$rc_file"

# Capture conversation ID from JSON output if available (enables context-preserving --resume on retries & rework)
if [ -s "$out_file" ] && command -v jq >/dev/null 2>&1; then
  cid="$(jq -r '(.conversationId // .conversation_id // .sessionId // .session_id // empty) | select(type=="string")' "$out_file" 2>/dev/null | head -1 || true)"
  [ -n "$cid" ] && printf '%s\n' "$cid" > "$run_dir/conv.id"
fi

printf 'done\n' > "$state_file"
rm -f "$run_dir/pid"
exit "$rc"
