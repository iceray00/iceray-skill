# Ledger

> Single source of truth for task state. Update in the same turn as every dispatch, verification, rework, or status change.
> Statuses: queued / blocked / in_progress / verification / accepted / rework / failed / expired
> After context compaction: re-read <SKILL_DIR>/SKILL.md first, then this ledger and .agent-lead/plan.md before continuing.

- Project: <path>
- Plan: .agent-lead/plan.md (approved on <date>)
- Current focus: <item currently being verified or awaited>

## Tasks

| Task | Acceptance Criteria | Dependencies | Backend / Model / Worker ID | Status | Evidence / Result | Next Step | Lessons / Failure Cause |
|---|---|---|---|---|---|---|---|
| T1 <title> | <verifiable fact> | — | — | queued | — | Write brief | — |

## Dispatch Log

| Time | Task | Backend / Mode | Worker ID | Workdir (.tmp/.agent-lead/...) | Brief | Dispatch HEAD | Result |
|---|---|---|---|---|---|---|---|

## Working Stack

- Stack A: Frame 1 — goal: <goal>; inducedByTask: —; returnTo: —

## Open Questions

- <question> -> blocks: <tasks>; see .agent-lead/questions.md
