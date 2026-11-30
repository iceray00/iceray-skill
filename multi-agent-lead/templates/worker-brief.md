# Task <TASK_ID>: <One-sentence goal>

You are the implementer on this project. Below is the complete task specification — you cannot see prior discussions, so rely strictly on this document.

## Goal

<Desired outcome and why it matters. Describe what the world looks like once complete.>

## Background

<Relevant existing code, design decisions, and conventions. Cite exact paths, e.g., Baz() in src/foo/bar.ts.>

## File Scope

- Allowed to modify: <paths or globs>
- Read-only reference: <paths>
- Do not modify files outside this scope. If you believe an out-of-scope edit is necessary, stop and explain why in your report instead of expanding scope on your own.

## Requirements

1. <Requirement>
2. <Requirement>

## Acceptance Criteria

Every item below must hold when finished (the verifier will re-run these independently):

- [ ] `<command>` -> <expected output>
- [ ] <Verifiable file or behavioral fact>

## Prohibitions

- Do not run `git commit`, `git push`, `git reset`, `git stash`, or alter git config.
- Do not modify or delete anything under `.agent-lead/`.
- Do not delete tests, skip tests, or write placeholder implementations just to make tests pass.
- Do not perform unrelated refactors or "drive-by optimizations."

## Report Format

End your turn using this exact format, reporting honestly (mark Partial/Blocked if incomplete):

```text
Status: Complete | Partial | Blocked
Modified Files:
- <path>: <what changed>
Commands Run & Results:
- <command>: <pass / fail + key output>
Incomplete / Deviations:
- <write "None" if none>
Notes for Verifier:
- <risks, assumptions, uncertainties; write "None" if none>
```
