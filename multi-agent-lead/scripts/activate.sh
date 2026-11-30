#!/usr/bin/env bash
# Activate the multi-agent-lead workflow: initialize .agent-lead/ and pre-check paseo and/or agy backends.
# Usage: activate.sh [project_dir, default: current directory]
set -u

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROJECT="$(cd "${1:-$PWD}" && pwd)" || { echo "Project directory does not exist: ${1:-}" >&2; exit 64; }
backends=0

# 1. Initialize project working directories
mkdir -p "$PROJECT/.agent-lead/briefs" "$PROJECT/.agent-lead/.agy-workers"
if [ ! -e "$PROJECT/.agent-lead/ledger.md" ]; then
  LEAD_SKILL_DIR="$SKILL_DIR" perl -pe 's/<SKILL_DIR>/$ENV{LEAD_SKILL_DIR}/g' "$SKILL_DIR/templates/ledger.md" > "$PROJECT/.agent-lead/ledger.md"
fi
echo "[ok]   Workflow dir: $PROJECT/.agent-lead"
if git -C "$PROJECT" rev-parse --git-dir >/dev/null 2>&1; then
  exclude="$(git -C "$PROJECT" rev-parse --git-path info/exclude)"
  case "$exclude" in /*) ;; *) exclude="$PROJECT/$exclude" ;; esac
  if ! grep -qxF '.agent-lead/' "$exclude" 2>/dev/null; then
    mkdir -p "$(dirname "$exclude")" && echo '.agent-lead/' >> "$exclude"
    echo "[ok]   Added .agent-lead/ to .git/info/exclude (local only)"
  fi
  echo "[ok]   git HEAD: $(git -C "$PROJECT" rev-parse --short HEAD 2>/dev/null || echo 'no commits')"
  if ! git -C "$PROJECT" check-ignore -q .tmp/.agent-lead/x 2>/dev/null; then
    echo '.tmp/.agent-lead/' >> "$exclude"
    echo "[ok]   Added .tmp/.agent-lead/ to .git/info/exclude (local only)"
  fi
else
  echo "[warn] Not a git repository: git diff verification and worktree isolation will not be available"
fi
mkdir -p "$PROJECT/.tmp/.agent-lead"
echo "[ok]   Worker workdirs root: $PROJECT/.tmp/.agent-lead"
existing="$(LEAD_PROJECT="$PROJECT" bash "$SKILL_DIR/scripts/workdir.sh" list)"
case "$existing" in "("*|"（"*) ;; *) echo "[info] Existing workdirs (check before dispatching; ask user before merging related tasks):"; printf '%s\n' "$existing" | sed 's/^/         /' ;; esac

# 2. Pre-check backend A: paseo (Codex / Claude Code)
if command -v paseo >/dev/null 2>&1; then
  if paseo status >/dev/null 2>&1; then
    backends=$((backends + 1))
    echo "[ok]   Backend available: paseo daemon reachable"
    codex_models="$(paseo provider models codex -q 2>/dev/null || paseo provider models codex 2>/dev/null || true)"
    claude_models="$(paseo provider models claude 2>/dev/null || true)"
    if [ -n "$codex_models" ]; then
      echo "[ok]   paseo codex models detected (configure LEAD_WORKER_FAST / LEAD_WORKER_STRONG or pass codex/<model>)"
    else
      echo "[warn] paseo codex provider returned no models (pass another provider/model or use agy)"
    fi
    if [ -n "${LEAD_WORKER_FAST:-}" ]; then echo "[info] LEAD_WORKER_FAST=$LEAD_WORKER_FAST"; fi
    if [ -n "${LEAD_WORKER_STRONG:-}" ]; then echo "[info] LEAD_WORKER_STRONG=$LEAD_WORKER_STRONG"; fi
    if [ -n "${LEAD_SUPERVISOR:-}" ]; then
      echo "[info] LEAD_SUPERVISOR=$LEAD_SUPERVISOR"
    elif [ -n "$claude_models" ]; then
      echo "[info] paseo claude provider available (set LEAD_SUPERVISOR=claude/<model> for Mode B supervised dispatch)"
    fi
    running="$(paseo ls --label lead=worker --json 2>/dev/null | jq -r '.[] | select(.status=="running") | "\(.shortId) \(.name)"' 2>/dev/null || true)"
    [ -n "$running" ] && { echo "[info] Currently running paseo workers:"; printf '%s\n' "$running" | sed 's/^/         /'; }
    bash "$SKILL_DIR/scripts/check-session.sh" --caller || true
  else
    echo "[warn] paseo is installed but daemon is unreachable (try: paseo start)"
  fi
else
  echo "[info] paseo not installed (skipping paseo backend)"
fi

# 3. Pre-check backend B: agy (Google Antigravity CLI)
if command -v agy >/dev/null 2>&1; then
  backends=$((backends + 1))
  echo "[ok]   Backend available: agy CLI ($(command -v agy))"
  echo "[info] agy settings: model=${LEAD_AGY_MODEL:-<default>} mode=${LEAD_AGY_MODE:-accept-edits} effort=${LEAD_EFFORT:-high}"
else
  echo "[info] agy CLI not installed (skipping agy backend)"
fi

if [ "$backends" -eq 0 ]; then
  echo "[FAIL] No worker backend available: install/start either 'paseo' or 'agy' (Google Antigravity CLI)"
  exit 1
fi

exit 0
