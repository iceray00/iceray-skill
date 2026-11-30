#!/usr/bin/env bash
# Watch a paseo or agy worker until it genuinely stops.
#   429 / rate limit                     -> exponential backoff, then resume the same worker
#   Text finished but stream never closes -> stop worker; exit 0 if final report is present, else exit 5
#   Other errors                         -> return immediately for the Lead to adjudicate
# Usage: watch.sh <worker-id> [--send <message-file>]
#   --send  Send message file first (rework / continuation), then watch
# Exit codes: 0=done  2=non-rate-limit error (incl. permission prompt or shared session)
#             3=wait timeout still running  4=rate-limit retries exhausted  5=stalled and interrupted without full report
# Env vars: LEAD_MAX_NUDGES(8)  LEAD_WAIT_TIMEOUT(3600s)  LEAD_POLL(300s)  LEAD_STALL_SECS(600s)
#           LEAD_BACKOFF(60s, doubles up to 600s)  LEAD_RATE_RE  LEAD_DONE_RE
set -u

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
usage() { echo "Usage: watch.sh <worker-id> [--send <message-file>]" >&2; exit 64; }
id="${1:-}"; [ -n "$id" ] || usage; shift
send_file=""
if [ $# -gt 0 ]; then
  { [ "$1" = "--send" ] && [ $# -eq 2 ]; } || usage
  send_file="$2"
  [ -s "$send_file" ] || { echo "Message file does not exist or is empty: $send_file" >&2; exit 64; }
fi

MAX_NUDGES="${LEAD_MAX_NUDGES:-8}"
WAIT_TIMEOUT="${LEAD_WAIT_TIMEOUT:-3600}"
POLL="${LEAD_POLL:-300}"
STALL_SECS="${LEAD_STALL_SECS:-600}"
backoff="${LEAD_BACKOFF:-60}"
RATE_RE="${LEAD_RATE_RE:-(^|[^0-9])429([^0-9]|$)|too many requests|rate[ _-]?limit|overloaded|resource_exhausted|quota exceeded}"
DONE_RE="${LEAD_DONE_RE:-(Status|状态)[:：][[:space:]]*(Complete|Partial|Blocked|完成|部分完成|受阻)}"
# Must not contain words matching RATE_RE
NUDGE='The previous turn was interrupted by a transient API failure. Please resume the original task from where you left off without starting over, and report using the format specified in the brief when finished.'

nudges=0; status=""; msg=""; res=""

# ==============================================================================
# Backend B: agy worker (worker ID starts with "agy:")
# ==============================================================================
case "$id" in
  agy:*)
    project="${LEAD_PROJECT:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
    run_dir=""
    if [ -f "$project/.agent-lead/.agy-workers/$id" ]; then
      run_dir="$(head -1 "$project/.agent-lead/.agy-workers/$id")"
    else
      run_dir="$(ls -d "$project/.tmp/.agent-lead"/*/.runs/"${id#agy:}" 2>/dev/null | head -1 || true)"
    fi
    [ -n "$run_dir" ] && [ -d "$run_dir" ] || { echo "LEAD_WATCH result=ERROR worker=$id status=missing nudges=0"; echo "--- Error"; echo "agy worker run directory not found for $id"; exit 2; }

    agy_report() { # agy_report <exit-code> <result> [note]
      echo "LEAD_WATCH result=$2 worker=$id status=${status:-unknown} nudges=$nudges${3:+ note=$3}"
      if [ "${status:-}" = error ]; then
        echo "--- Error"; printf '%s\n' "$msg"
      else
        echo "--- Worker Output"
        printf '%s\n' "${msg:-}"
      fi
      exit "$1"
    }

    agy_start_turn() { # agy_start_turn <prompt-file>
      local cur next
      cur="$(cat "$run_dir/turn" 2>/dev/null || echo 0)"
      next=$((cur + 1))
      cp "$1" "$run_dir/prompt-$next.md"
      printf '%s\n' "$next" > "$run_dir/turn"
      nohup bash "$SKILL_DIR/scripts/agy-turn.sh" "$run_dir" "$next" </dev/null >/dev/null 2>&1 &
      printf '%s\n' "$!" > "$run_dir/pid"
    }

    if [ -n "$send_file" ]; then
      if [ -f "$run_dir/pid" ] && kill -0 "$(cat "$run_dir/pid")" 2>/dev/null; then
        status="error"; msg="Cannot --send while agy worker $id is still running"; agy_report 2 ERROR
      fi
      agy_start_turn "$send_file"
    fi

    start=$SECONDS
    while :; do
      turn="$(cat "$run_dir/turn" 2>/dev/null || echo 0)"
      out_file="$run_dir/turn-$turn.out"
      err_file="$run_dir/turn-$turn.err"
      rc_file="$run_dir/turn-$turn.rc"
      fp=""
      fp_at=$SECONDS

      # Wait for current turn to finish
      while [ ! -f "$rc_file" ]; do
        pid="$(cat "$run_dir/pid" 2>/dev/null || true)"
        if [ -n "$pid" ] && ! kill -0 "$pid" 2>/dev/null; then
          sleep 1
          [ -f "$rc_file" ] && break
          printf '1\n' > "$rc_file"
          break
        fi
        cur_fp="$(wc -c "$out_file" "$err_file" 2>/dev/null | tr '\n' ' ' || true)"
        if [ "$cur_fp" != "$fp" ]; then fp="$cur_fp"; fp_at=$SECONDS; fi
        if [ $((SECONDS - fp_at)) -ge "$STALL_SECS" ] && [ -s "$out_file" ]; then
          [ -n "$pid" ] && kill "$pid" 2>/dev/null || true
          rm -f "$run_dir/pid"
          msg="$(cat "$out_file")"
          if printf '%s' "$msg" | grep -qE "$DONE_RE"; then status="idle"; agy_report 0 DONE stalled-after-report; fi
          status="stalled"; agy_report 5 STALLED
        fi
        if [ $((SECONDS - start)) -ge "$WAIT_TIMEOUT" ]; then
          status="running"; msg="agy worker $id still running after ${WAIT_TIMEOUT}s"; agy_report 3 TIMEOUT
        fi
        sleep "${LEAD_AGY_POLL:-2}"
      done

      rc="$(cat "$rc_file" 2>/dev/null || echo 1)"
      if [ "$rc" = "0" ]; then
        status="idle"
        if [ -s "$out_file" ] && command -v jq >/dev/null 2>&1; then
          extracted="$(jq -r '(.result // .response // .text // .message // empty) | select(type=="string")' "$out_file" 2>/dev/null || true)"
          if [ -n "$extracted" ]; then msg="$extracted"; else msg="$(cat "$out_file")"; fi
        else
          msg="$(cat "$out_file" 2>/dev/null || true)"
        fi
        agy_report 0 DONE
      fi

      status="error"
      msg="$(cat "$err_file" "$out_file" 2>/dev/null | tail -c 4000)"
      grep -qiE "$RATE_RE" <<<"$msg" || agy_report 2 ERROR
      [ "$nudges" -ge "$MAX_NUDGES" ] && agy_report 4 RATE_LIMIT_EXHAUSTED

      nudges=$((nudges + 1))
      echo "[watch] agy rate-limited ($nudges/$MAX_NUDGES): waiting ${backoff}s before resuming worker" >&2
      sleep "$backoff"
      backoff=$((backoff * 2)); [ "$backoff" -gt 600 ] && backoff=600
      nudge_tmp="$run_dir/nudge-$nudges.md"
      if [ -s "$run_dir/conv.id" ]; then
        printf '%s\n' "$NUDGE" > "$nudge_tmp"
      else
        {
          printf '%s\n\n' "$NUDGE"
          cat "$run_dir/prompt-0.md"
        } > "$nudge_tmp"
      fi
      agy_start_turn "$nudge_tmp"
    done
    ;;
esac

# ==============================================================================
# Backend A: paseo worker
# ==============================================================================
logs()      { paseo logs "$id" "$@" 2>/dev/null; }
progress()  { logs | sort -u | cksum; }   # Deduplicated fingerprint so duplicate upstream retries do not count as progress
last_text() { logs --filter text --tail 1; }

# Paseo queues inter-agent messages for ~2s before delivery; wait until timeline changes before calling `paseo wait`
send() {
  local before i
  if [ "$(paseo inspect "$id" --json 2>/dev/null | jq -r '.Provider // empty')" = claude ] \
     && ! bash "$SKILL_DIR/scripts/check-session.sh" "$id" >&2; then
    msg="Refused to send: agent $id shares a session with the Lead or another agent"; report 2 SHARED_SESSION
  fi
  before="$(logs | cksum)"
  paseo send "$id" --no-wait "$@" >/dev/null 2>&1 || return 1
  for i in 1 2 3 4 5 6 7 8 9 10; do
    sleep 1
    [ "$(logs | cksum)" != "$before" ] && return 0
  done
  return 0
}

report() { # report <exit-code> <result> [note]
  echo "LEAD_WATCH result=$2 worker=$id status=${status:-unknown} nudges=$nudges${3:+ note=$3}"
  if [ "${status:-}" = error ]; then
    echo "--- Error"; printf '%s\n' "$msg"
    echo "--- Recent activity"; logs --tail 5
  else
    echo "--- Recent activity"
    if [ -n "${msg:-}" ]; then printf '%s\n' "$msg"; else printf '%s\n' "${res:-}"; fi
  fi
  exit "$1"
}

if [ -n "$send_file" ]; then
  send --prompt-file "$send_file" || { msg="paseo send failed"; report 2 ERROR; }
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
  echo "[watch] Rate-limited ($nudges/$MAX_NUDGES): waiting ${backoff}s before resuming agent" >&2
  sleep "$backoff"
  backoff=$((backoff * 2)); [ "$backoff" -gt 600 ] && backoff=600
  send "$NUDGE" || { msg="paseo send failed"; report 2 ERROR; }
  fp="$(progress)"; fp_at=$SECONDS
done
