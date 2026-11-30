# multi-agent-lead

A multi-agent Lead/Worker orchestration skill for **Claude Code**, **Codex (via paseo)**, and **Google Antigravity (`agy`)**: the Lead plans, clarifies boundaries, decomposes tasks, and independently verifies every change, while worker agents execute all implementation, testing, and rework — complete with automatic 429 rate-limit recovery, stalled-stream detection, isolated per-task working directories, a compaction-resilient disk ledger, and paseo Claude Code session-isolation safeguards.

```text
Human ── approves plan / answers boundary questions ──┐
                                                      ▼
Lead   Claude Code or Google Antigravity (agy)
       Plan -> Ledger -> Ask Human -> Brief -> Dispatch -> Verify Diffs -> Accept / Rework / Re-plan
           │                                                │
           ├── paseo backend (Codex / Claude Code)          └── agy backend (Antigravity CLI)
           ▼                                                    ▼
Worker Codex (fast / strong / --profile)                   Worker agy (-p / --resume / --effort)
       + optional lightweight Supervisor (paseo)                  Standalone — no paseo required
```

## Key Features

- **Dual-backend support (`paseo` + `agy`)**: Dispatch implementation to Codex or Claude Code via `paseo`, or directly to Google Antigravity (`agy` CLI) with conversation-preserving `--resume` on rework and retries — no `paseo` required when using `agy`.
- **Model-agnostic & configurable**: Never locked to a single model alias — configure `LEAD_WORKER_FAST`, `LEAD_WORKER_STRONG`, `LEAD_SUPERVISOR`, `LEAD_AGY_MODEL`, pass explicit `<provider>/<model>` or `agy/<model>`, or reuse any paseo `--profile <name>`.
- **Strict Lead/Worker separation**: The Lead never edits application code — it maintains `.agent-lead/` (plan, ledger, briefs, lessons) and verifies worker changes personally via `git diff` and independent test/build runs.
- **Automatic 429 & stalled-stream recovery**: `scripts/watch.sh` monitors both `paseo` and `agy` workers in the background, backs off exponentially on rate limits and resumes the exact same worker session, detects hung streams, and surfaces real errors immediately.
- **Per-task working directories**: `scripts/workdir.sh` creates `.tmp/.agent-lead/<slug>/` with automatic `TASK.md` logs and merge collision safeguards.
- **Compaction-resilient state**: Task state lives on disk in `.agent-lead/ledger.md` with explicit post-compaction reload rules — zero hooks or `settings.json` modifications required.
- **Capped rework ladder**: After 2 failed rework rounds on the standard tier, forces root-cause diagnosis, logs lessons, and escalates to a strong-tier worker instead of looping indefinitely.
- **Paseo session-trap protection**: `scripts/check-session.sh` and `scripts/session_branches.py` detect, prevent, and recover from the paseo Claude Code `--resume` branch-sharing issue.

## Usage

After installing, restart your agent session and invoke in any project:

```text
/multi-agent-lead Implement the webhook retry queue with exponential backoff
/multi-agent-lead --backend agy Refactor the auth middleware and add unit tests
/multi-agent-lead --supervised --profile codex-fast Migrate database queries to v2 schema
```

See [INSTALL.md](INSTALL.md) for prerequisites, environment variables, installation paths (Claude Code, Codex, and Antigravity), and verification commands.

## Package Structure

```text
SKILL.md                    Lead workflow specification
README.md                   Overview and architecture
INSTALL.md                  Prerequisites, configuration, install & verification guide
scripts/activate.sh         Initializes .agent-lead/, configures local git exclude, checks paseo & agy backends
scripts/dispatch.sh         Dispatches a worker via paseo or agy and prints the worker ID
scripts/workdir.sh          Manages .tmp/.agent-lead/<slug>/ directories and TASK.md logs
scripts/supervise.sh        Launches an optional paseo supervisor with session-isolation checks
scripts/watch.sh            Watches paseo or agy workers with 429 backoff/resume, stall guard, and --send rework
scripts/check-session.sh    Read-only checker for paseo Claude Code session isolation (--caller / --audit / <id>)
scripts/session_branches.py Read-only inspector to list and recover branches in a Claude Code .jsonl session file
templates/                  Worker brief, supervisor brief, ledger, and human questions templates
references/research.md      Evidence-led loop for research, analysis, and comparison tasks
```

## Credits & Attribution

Workflow methodology inspired by `how-to-be-a-chamberlain` from [ssyram/prompts](https://github.com/ssyram/prompts), substantially engineered with dual-backend (`paseo` + `agy`) CLI orchestration scripts, watcher automation, per-task working directories, and session-isolation diagnostics.
