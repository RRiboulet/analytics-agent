---
name: recall
description: "Reconstruct project context from a handoff, repository state and available session history when requested."
---

Scope the request to the named project and period. Start with the supplied handoff or relevant notes under `${CODEX_HOME:-$HOME/.codex}/handoffs`. Use available session context only for this project. Avoid unrelated transcripts, secret files and raw logs.

Check `git status -sb`, `git worktree list`, `git log -10 --oneline --decorate`, staged and unstaged diff summaries, and `git stash list`. Match the current branch to the plan, spec, tickets and relevant PRs when accessible. Distinguish stashed, uncommitted, committed and merged work. Verify old claims against the present checkout.

Return the goal, decisions, current state, last verified checks, uncertainties and next useful action. Cite revisions or paths. Keep recovery read-only and disclose unavailable history.
