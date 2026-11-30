#!/usr/bin/env bash
# Per-task working directory: <project-root>/.tmp/.agent-lead/<slug>/.
# <slug> is also the paseo session title ([Worker] <slug> / [Supervisor] <slug>).
# Usage:
#   workdir.sh list                                         List existing workdirs and their tasks
#   workdir.sh ensure <slug> <TASK_ID> <goal> [--merge]
#       Missing -> create with TASK.md, print absolute path to stdout
#       Exists for same TASK_ID -> reuse (rework); belongs to another task -> exit 3 unless --merge is passed
#   workdir.sh log <slug> <entry>                           Append a dispatch record to TASK.md
# Project root defaults to git top-level or current directory; override with LEAD_PROJECT.
set -euo pipefail

PROJECT="${LEAD_PROJECT:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
ROOT="$PROJECT/.tmp/.agent-lead"

check_name() {
  [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,47}$ ]] || {
    echo "Invalid workdir slug: '$1' (use ASCII letters, digits, . _ -, <= 48 chars, e.g. auth-retry-queue)" >&2; exit 64; }
}
field() { sed -n "s/^- $2[:：] *//p" "$1" 2>/dev/null | head -1; }

cmd="${1:-}"; shift || true
case "$cmd" in
  list)
    [ -d "$ROOT" ] || { echo "($ROOT does not exist yet; no existing tasks)"; exit 0; }
    found=0
    for d in "$ROOT"/*/; do
      [ -d "$d" ] || continue; found=1
      n="$(basename "$d")"; t="$d/TASK.md"
      tid="$(field "$t" "Task ID")"; [ -n "$tid" ] || tid="$(field "$t" "任务ID")"
      created="$(field "$t" "Created")"; [ -n "$created" ] || created="$(field "$t" "建立")"
      goal="$(field "$t" "Goal")"; [ -n "$goal" ] || goal="$(field "$t" "目标")"
      printf '%s\ttask=%s\tcreated=%s\tgoal=%s\n' "$n" "$tid" "$created" "$goal"
    done
    [ "$found" = 1 ] || echo "(no existing tasks under $ROOT)" ;;
  ensure)
    [ $# -ge 3 ] || { echo "Usage: workdir.sh ensure <slug> <TASK_ID> <goal> [--merge]" >&2; exit 64; }
    name="$1"; task="$2"; goal="$3"; merge="${4:-}"
    check_name "$name"
    wd="$ROOT/$name"
    if [ -d "$wd" ]; then
      old="$(field "$wd/TASK.md" "Task ID")"; [ -n "$old" ] || old="$(field "$wd/TASK.md" "任务ID")"
      if [ "$old" != "$task" ] && [ "$merge" != "--merge" ]; then
        echo "Workdir already exists and belongs to task '${old:-?}': $wd" >&2
        echo "Same initiative -> ask user whether to merge and re-run with --merge; otherwise choose a new slug" >&2
        exit 3
      fi
      [ "$old" = "$task" ] || printf -- '- %s Merged task %s: %s\n' "$(date '+%F %T')" "$task" "$goal" >> "$wd/TASK.md"
    else
      mkdir -p "$wd"
      cat > "$wd/TASK.md" <<EOF
# $name

- Session title: [Worker] $name / [Supervisor] $name
- Task ID: $task
- Goal: $goal
- Created: $(date '+%F %T')

## Log

EOF
    fi
    echo "$wd" ;;
  log)
    [ $# -ge 2 ] || { echo "Usage: workdir.sh log <slug> <entry>" >&2; exit 64; }
    check_name "$1"
    [ -f "$ROOT/$1/TASK.md" ] || { echo "Workdir not found: $ROOT/$1" >&2; exit 1; }
    printf -- '- %s %s\n' "$(date '+%F %T')" "$2" >> "$ROOT/$1/TASK.md" ;;
  *)
    echo "Usage: workdir.sh list | ensure <slug> <TASK_ID> <goal> [--merge] | log <slug> <entry>" >&2; exit 64 ;;
esac
