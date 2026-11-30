#!/usr/bin/env bash
# Dispatch a worker via paseo (Codex / Claude Code) or agy (Google Antigravity CLI).
# Returns immediately and prints only the worker ID to stdout.
# Usage: dispatch.sh <TASK_ID> <target> <brief-file> [--workdir <slug>] [--merge] [extra backend args...]
#   Targets:
#     agy | agy:strong | agy/<model>  -> Google Antigravity CLI (agy --print --output-format json)
#     fast | strong                   -> paseo backend using LEAD_WORKER_FAST / LEAD_WORKER_STRONG
#     <provider>/<model>              -> paseo backend passed as-is (e.g. codex/<model> or from a paseo profile)
#     <model-id>                      -> paseo Codex worker (codex/<model-id>)
#   --workdir <slug>                  -> Working dir .tmp/.agent-lead/<slug>/ (default: TASK_ID)
#   --merge                           -> Allow reusing a workdir owned by another task ID (after user approval)
# Env vars:
#   LEAD_WORKER_FAST / LEAD_WORKER_STRONG / LEAD_THINKING / LEAD_MODE (paseo)
#   LEAD_AGY_MODEL / LEAD_AGY_STRONG_MODEL / LEAD_AGY_MODE / LEAD_EFFORT (agy)
set -euo pipefail

[ $# -ge 3 ] || { echo "Usage: dispatch.sh <TASK_ID> <agy|agy:strong|agy/model|fast|strong|provider/model> <brief-file> [--workdir <slug>] [--merge] [extra args...]" >&2; exit 64; }
task="$1"; target="$2"; brief="$3"; shift 3
SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

name="$task"; merge=""; extra=()
while [ $# -gt 0 ]; do
  case "$1" in
    --workdir) name="$2"; shift 2 ;;
    --merge)   merge="--merge"; shift ;;
    *)         extra+=("$1"); shift ;;
  esac
done

[ -s "$brief" ] || { echo "Brief does not exist or is empty: $brief" >&2; exit 64; }
brief="$(cd "$(dirname "$brief")" && pwd)/$(basename "$brief")"

project="${LEAD_PROJECT:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
goal="$(sed -n 's/^# *//p' "$brief" | head -1)"
wd="$(LEAD_PROJECT="$project" bash "$SKILL_DIR/scripts/workdir.sh" ensure "$name" "$task" "${goal:-$task}" $merge)"

prompt="## Working Directory

- Project root: $project (all relative paths below are relative to this root)
- Your working directory: $wd
- Place all temporary files, logs, drafts, and intermediate artifacts inside your working directory — not in /tmp or elsewhere in the repo.
- Modify project code under the project root strictly within File Scope.

$(cat "$brief")"

# --- Backend B: Google Antigravity CLI (agy) ---
case "$target" in
  agy|agy:strong|agy/*)
    command -v agy >/dev/null 2>&1 || { echo "agy CLI not found in PATH" >&2; exit 1; }
    case "$target" in
      agy)        agy_model="${LEAD_AGY_MODEL:-}"; effort="${LEAD_EFFORT:-high}" ;;
      agy:strong) agy_model="${LEAD_AGY_STRONG_MODEL:-${LEAD_AGY_MODEL:-}}"; effort="${LEAD_EFFORT:-max}" ;;
      agy/*)      agy_model="${target#agy/}"; effort="${LEAD_EFFORT:-high}" ;;
    esac
    agy_mode="${LEAD_AGY_MODE:-accept-edits}"
    run_id="$(date '+%Y%m%d%H%M%S')-$$"
    worker_id="agy:$run_id"
    run_dir="$wd/.runs/$run_id"
    mkdir -p "$run_dir" "$project/.agent-lead/.agy-workers"
    printf '%s\n' "$run_dir" > "$project/.agent-lead/.agy-workers/$worker_id"
    {
      printf 'AGY_PROJECT=%q\n' "$project"
      printf 'AGY_WD=%q\n' "$wd"
      printf 'AGY_TASK=%q\n' "$task"
      printf 'AGY_MODEL=%q\n' "$agy_model"
      printf 'AGY_EFFORT=%q\n' "$effort"
      printf 'AGY_MODE=%q\n' "$agy_mode"
      printf 'AGY_EXTRA=('
      for a in ${extra[@]+"${extra[@]}"}; do printf ' %q' "$a"; done
      printf ' )\n'
    } > "$run_dir/meta.sh"
    printf '%s\n' "$prompt" > "$run_dir/prompt-0.md"
    printf '0\n' > "$run_dir/turn"
    nohup bash "$SKILL_DIR/scripts/agy-turn.sh" "$run_dir" 0 </dev/null >/dev/null 2>&1 &
    printf '%s\n' "$!" > "$run_dir/pid"
    LEAD_PROJECT="$project" bash "$SKILL_DIR/scripts/workdir.sh" log "$name" "Worker $worker_id (agy/${agy_model:-default}, effort=$effort, task $task) brief=$brief" || true
    echo "$worker_id"
    exit 0 ;;
esac

# --- Backend A: paseo (Codex / Claude Code / custom provider) ---
command -v paseo >/dev/null 2>&1 || { echo "paseo not found in PATH (use 'agy' target or start paseo)" >&2; exit 1; }

resolve_paseo_default() {
  local tier="$1" env_val="$2"
  if [ -n "$env_val" ]; then
    case "$env_val" in */*) printf '%s' "$env_val" ;; *) printf 'codex/%s' "$env_val" ;; esac
    return 0
  fi
  local first
  first="$(paseo provider models codex -q 2>/dev/null | awk 'NF{print $1; exit}' || true)"
  if [ -n "$first" ]; then
    printf 'codex/%s' "$first"
    return 0
  fi
  echo "Set LEAD_WORKER_${tier} (e.g. codex/<model>), pass an explicit <provider>/<model>, or use 'agy'" >&2
  exit 64
}

case "$target" in
  fast)   provider="$(resolve_paseo_default FAST "${LEAD_WORKER_FAST:-}")";     thinking="${LEAD_THINKING:-high}"; mode="${LEAD_MODE:-full-access}" ;;
  strong) provider="$(resolve_paseo_default STRONG "${LEAD_WORKER_STRONG:-}")"; thinking="${LEAD_THINKING:-max}";  mode="${LEAD_MODE:-full-access}" ;;
  */*)    provider="$target";                                                   thinking="${LEAD_THINKING:-}";     mode="${LEAD_MODE:-}" ;;
  *)      provider="codex/$target";                                             thinking="${LEAD_THINKING:-high}"; mode="${LEAD_MODE:-full-access}" ;;
esac

opts=(--provider "$provider")
[ -n "$thinking" ] && opts+=(--thinking "$thinking")
[ -n "$mode" ] && opts+=(--mode "$mode")

out="$(paseo run "${opts[@]}" \
  --title "[Worker] $name" --label lead=worker --label "task=$task" --label "workdir=$name" \
  --cwd "$wd" --no-wait --json ${extra[@]+"${extra[@]}"} -- "$prompt")"

id="$(printf '%s' "$out" | jq -r '.agentId // empty' 2>/dev/null || true)"
[ -n "$id" ] || { echo "Dispatch failed; paseo output:" >&2; printf '%s\n' "$out" >&2; exit 1; }
LEAD_PROJECT="$project" bash "$SKILL_DIR/scripts/workdir.sh" log "$name" "Worker $id ($provider, task $task) brief=$brief" || true
echo "$id"
