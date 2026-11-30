#!/usr/bin/env bash
# Read-only check for whether a paseo agent shares a Claude Code session file with another agent (especially the Lead).
# Usage:
#   check-session.sh <agent-id>   Check if this agent's session is isolated; exit 0=isolated, 1=shared, 2=unknown
#   check-session.sh --caller     Inspect Lead's own session ID, sharers, and whether create_agent would leak resume
#   check-session.sh --audit      List all agent groups sharing the same sessionId
# Env vars: PASEO_HOME (default ~/.paseo), LEAD_SESSION_WAIT (seconds to wait for sessionId, default 60)
set -u

PH="${PASEO_HOME:-$HOME/.paseo}"
AG="$PH/agents"
[ -d "$AG" ] || { echo "[info] paseo agents record directory not found: $AG (set PASEO_HOME if using paseo)" >&2; exit 2; }

record() {
  local id="$1" full f
  f="$(ls "$AG"/*/"$id"*.json 2>/dev/null | head -1)"
  if [ -z "$f" ]; then
    full="$(paseo inspect "$id" --json 2>/dev/null | jq -r '.Id // empty' 2>/dev/null)"
    [ -n "$full" ] && f="$(ls "$AG"/*/"$full".json 2>/dev/null | head -1)"
  fi
  printf '%s' "$f"
}
sid_of()   { jq -r '.persistence.sessionId // empty' "$1" 2>/dev/null; }
prov_of()  { jq -r '.persistence.provider // .provider // empty' "$1" 2>/dev/null; }
title_of() { jq -r '.title // .config.title // .persistence.metadata.title // "?"' "$1" 2>/dev/null; }
sharers() {
  local sid="$1"; shift
  grep -l -- "\"sessionId\":\"$sid\"\|\"sessionId\": \"$sid\"" "$AG"/*/*.json 2>/dev/null | while read -r f; do
    skip=0; for x in "$@"; do [ "$f" = "$x" ] && skip=1; done
    [ "$skip" = 1 ] && continue
    [ "$(sid_of "$f")" = "$sid" ] && echo "         $(basename "$f" .json | cut -c1-7)  $(prov_of "$f")  $(title_of "$f" | cut -c1-50)"
  done
}
caller_sids() {
  [ -n "${CLAUDE_CODE_SESSION_ID:-}" ] && echo "$CLAUDE_CODE_SESSION_ID"
  if [ -n "${PASEO_AGENT_ID:-}" ]; then
    local f; f="$(record "$PASEO_AGENT_ID")"; [ -n "$f" ] && sid_of "$f"
  fi
}

case "${1:-}" in
  --audit)
    jq -r 'select(.persistence.sessionId != null) | [.persistence.sessionId, .id[0:7], (.persistence.provider // "?"), ((.title // .persistence.metadata.title // "?") | tostring | .[0:50])] | @tsv' "$AG"/*/*.json 2>/dev/null \
      | sort | awk -F'\t' '{n[$1]++; l[$1]=l[$1] "\n         " $2 "  " $3 "  " $4} END {for (s in n) if (n[s] > 1) {print "[warn] Session " s " is shared by " n[s] " agents:" l[s]; bad=1} if (!bad) print "[ok]   No agents share a session"}'
    ;;
  --caller)
    [ -n "${PASEO_AGENT_ID:-}" ] || { echo "[info] Current session is not a paseo agent (no PASEO_AGENT_ID); paseo session trap does not apply"; exit 0; }
    f="$(record "$PASEO_AGENT_ID")"
    [ -n "$f" ] || { echo "[warn] Could not find paseo record for Lead ($PASEO_AGENT_ID)"; exit 2; }
    sid="$(sid_of "$f")"
    echo "[ok]   Lead: paseo agent ${PASEO_AGENT_ID:0:7}, session ${sid:-unknown}"
    others="$(sharers "$sid" "$f")"
    if [ -n "$others" ]; then
      echo "[warn] Lead's session file has also been written to by these agents (do not message them or type in their tabs):"; printf '%s\n' "$others"
    fi
    resume="$(jq -r '.config.providerOptions.extraArgs.resume // empty' "$f" 2>/dev/null)"
    if [ -n "$resume" ]; then
      echo "[warn] Lead's providerOptions contains resume=$resume: spawning claude subagents via create_agent will inherit it and write into Lead's session"
    else
      echo "[info] Lead's providerOptions currently has no resume flag; keep using CLI paseo run for claude helpers"
    fi
    ;;
  ""|-h|--help) sed -n '2,8p' "$0"; exit 64 ;;
  *)
    id="$1"; waited=0; f=""; sid=""
    while :; do
      f="$(record "$id")"; [ -n "$f" ] && sid="$(sid_of "$f")"
      [ -n "$sid" ] && break
      [ "$waited" -ge "${LEAD_SESSION_WAIT:-60}" ] && { echo "[warn] Agent $id does not have a sessionId yet (record: ${f:-none})"; exit 2; }
      sleep 3; waited=$((waited + 3))
    done
    bad=0
    for c in $(caller_sids | sort -u); do
      [ "$sid" = "$c" ] && { echo "[FAIL] Agent ${id:0:7} ($(prov_of "$f")) is using the Lead's own session $sid"; bad=1; }
    done
    others="$(sharers "$sid" "$f")"
    [ -n "$others" ] && { echo "[FAIL] Agent ${id:0:7}'s session $sid is also used by:"; printf '%s\n' "$others"; bad=1; }
    [ "$bad" = 0 ] && echo "[ok]   Agent ${id:0:7} ($(prov_of "$f")) has an isolated session: $sid"
    exit "$bad"
    ;;
esac
