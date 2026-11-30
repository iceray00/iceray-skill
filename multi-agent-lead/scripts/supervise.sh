#!/usr/bin/env bash
# Launch an optional paseo supervisor agent to dispatch and watch a worker until completion.
# Prints only the supervisor agent ID to stdout.
# Usage: supervise.sh <TASK_ID> <target> <brief-file> [--workdir <slug>] [--merge] [paseo run args...]
# Env vars: LEAD_SUPERVISOR (e.g. claude/haiku or claude/deepseek-flash), LEAD_SUPERVISOR_MODE (default: bypassPermissions)
set -euo pipefail

[ $# -ge 3 ] || { echo "Usage: supervise.sh <TASK_ID> <target> <brief-file> [--workdir <slug>] [--merge] [paseo run args...]" >&2; exit 64; }
task="$1"; model="$2"; brief="$3"; shift 3
[ -s "$brief" ] || { echo "Brief does not exist or is empty: $brief" >&2; exit 64; }
command -v paseo >/dev/null 2>&1 || { echo "supervise.sh requires paseo (for agy standalone, use dispatch.sh + watch.sh directly)" >&2; exit 1; }

name="$task"; merge=""; extra=()
while [ $# -gt 0 ]; do
  case "$1" in
    --workdir) name="$2"; shift 2 ;;
    --merge)   merge="--merge"; shift ;;
    *)         extra+=("$1"); shift ;;
  esac
done

supervisor="${LEAD_SUPERVISOR:-}"
if [ -z "$supervisor" ]; then
  first_claude="$(paseo provider models claude -q 2>/dev/null | awk 'NF{print $1; exit}' || true)"
  if [ -n "$first_claude" ]; then
    supervisor="claude/$first_claude"
  else
    echo "Set LEAD_SUPERVISOR (e.g. claude/<lightweight-model>) before running supervise.sh" >&2
    exit 64
  fi
fi

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
brief="$(cd "$(dirname "$brief")" && pwd)/$(basename "$brief")"
sup="${brief%.md}.supervisor.md"
project="${LEAD_PROJECT:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
goal="$(sed -n 's/^# *//p' "$brief" | head -1)"
wd="$(LEAD_PROJECT="$project" bash "$SKILL_DIR/scripts/workdir.sh" ensure "$name" "$task" "${goal:-$task}" $merge)"
wargs="--workdir $name${merge:+ --merge}"

LEAD_SKILL_DIR="$SKILL_DIR" LEAD_TASK="$task" LEAD_MODEL="$model" LEAD_BRIEF="$brief" LEAD_PROJECT="$project" LEAD_WD="$wd" LEAD_WARGS="$wargs" \
  perl -CSD -Mutf8 -pe 's/<SKILL_DIR>/$ENV{LEAD_SKILL_DIR}/g; s/<TASK_ID>/$ENV{LEAD_TASK}/g; s/<MODEL>/$ENV{LEAD_MODEL}/g; s/<BRIEF_PATH>/$ENV{LEAD_BRIEF}/g; s/<PROJECT_ROOT>/$ENV{LEAD_PROJECT}/g; s/<WORK_DIR>/$ENV{LEAD_WD}/g; s/<WORKDIR_ARGS>/$ENV{LEAD_WARGS}/g' \
  "$SKILL_DIR/templates/supervisor-brief.md" > "$sup"

sup_mode="${LEAD_SUPERVISOR_MODE:-bypassPermissions}"
out="$(paseo run \
  --provider "$supervisor" --mode "$sup_mode" \
  --title "[Supervisor] $name" --label lead=supervisor --label "task=$task" --label "workdir=$name" \
  --cwd "$wd" --no-wait --json ${extra[@]+"${extra[@]}"} -- "$(cat "$sup")")"
id="$(printf '%s' "$out" | jq -r '.agentId // empty' 2>/dev/null || true)"
[ -n "$id" ] || { echo "Failed to launch supervisor; paseo output:" >&2; printf '%s\n' "$out" >&2; exit 1; }

# Verify Claude Code supervisor has its own isolated session file (see SKILL.md "Paseo Session Trap")
case "$supervisor" in
  claude*)
    if ! chk="$(bash "$SKILL_DIR/scripts/check-session.sh" "$id" 2>&1)"; then
      printf '%s\n' "$chk" >&2
      if printf '%s' "$chk" | grep -q '^\[FAIL\]'; then
        paseo stop "$id" >/dev/null 2>&1
        echo "Supervisor $id shares a session with the Lead and has been stopped; do not message it and ask the user whether to archive it" >&2
        exit 1
      fi
      echo "[warn] Could not confirm supervisor session isolation; continuing" >&2
    fi ;;
esac
LEAD_PROJECT="$project" bash "$SKILL_DIR/scripts/workdir.sh" log "$name" "Supervisor $id ($supervisor, task $task) brief=$sup" || true
echo "$id"
