# Installing multi-agent-lead

Setup, configuration, verification, and uninstall guide (usable by humans or setup agents). Inspect each command's output; if a step fails, stop and report the raw output instead of bypassing it.

## Prerequisites

At least **one** worker backend (`paseo` or `agy`) plus standard shell utilities:

| Dependency | Purpose | Check |
|---|---|---|
| `bash`, `jq`, `perl`, `git`, `python3` | Required by orchestration scripts | `command -v jq perl git python3` |
| **Backend A — `paseo`** (optional if using `agy`) | Spawns Codex / Claude Code workers & optional supervisor | `paseo status` |
| **Backend B — `agy`** (optional if using `paseo`) | Spawns Google Antigravity CLI workers (`agy --print` / `--resume`) | `agy --help` |
| Lead agent (Claude Code or Antigravity) | Runs this skill as the Lead orchestrator | `claude --version` or `agy --help` |

Do not alter the user's models, API keys, or provider configs automatically if a prerequisite is missing — report what is missing clearly.

## Optional Environment Variables

Configure these in your shell profile if you want shorthand `fast` / `strong` / `agy` defaults (otherwise pass `<provider>/<model>`, `agy/<model>`, or `--profile <name>` explicitly):

```bash
# paseo backend defaults
export LEAD_WORKER_FAST="codex/<your-standard-codex-model>"
export LEAD_WORKER_STRONG="codex/<your-strong-codex-model>"
export LEAD_SUPERVISOR="claude/<your-lightweight-claude-model>"

# agy backend defaults
export LEAD_AGY_MODEL=""            # Optional: defaults to your agy default model
export LEAD_AGY_STRONG_MODEL=""     # Optional: model for agy:strong
export LEAD_AGY_MODE="accept-edits" # accept-edits (default) or auto
```

## Installation

Copy this skill directory into your agent's skill folder and mark `scripts/*.sh` and `scripts/session_branches.py` executable:

- **Claude Code (global)**: `${CLAUDE_CONFIG_DIR:-$HOME/.claude}/skills/multi-agent-lead/`
- **Codex / paseo agents (global)**: `~/.agents/skills/multi-agent-lead/`
- **Google Antigravity (global)**: `~/.gemini/config/skills/multi-agent-lead/`
- **Single-project (works for Claude Code & Antigravity)**: `<project>/.agents/skills/multi-agent-lead/` or `<project>/.claude/skills/multi-agent-lead/`

```bash
chmod +x <INSTALL_DIR>/scripts/*.sh <INSTALL_DIR>/scripts/session_branches.py
```

All scripts resolve paths relative to their own location. No hooks, `settings.json` edits, or paseo config modifications are required.

## Verification

```bash
SK="<INSTALL_DIR>"

ls -l "$SK/SKILL.md" "$SK/scripts/"      # Verify files exist and scripts are executable

# Pre-check available backends (paseo and/or agy) in a temporary directory
d="$(mktemp -d)" && bash "$SK/scripts/activate.sh" "$d"; rm -rf "$d"

# Optional (paseo users): audit for shared Claude Code sessions
bash "$SK/scripts/check-session.sh" --audit
```

## Post-Install Notes

- **Restart** existing agent sessions so the newly installed skill is discovered.
- Invoke with `/multi-agent-lead <task>` (optional flags: `--backend paseo|agy`, `--supervised`, `--profile <name>`).
- In each project, `activate.sh` creates `.agent-lead/` and `.tmp/.agent-lead/` and adds both to `.git/info/exclude` (local-only, never committed).

## Uninstall

Remove the installed `multi-agent-lead/` folder(s). Per-project `.agent-lead/` directories are work records and can be kept or deleted by the user.
