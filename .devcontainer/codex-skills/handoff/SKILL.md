---
name: handoff
description: Save a short continuation note for a future session when explicitly requested.
---

Use the requested destination or create a uniquely named Markdown file under `${CODEX_HOME:-$HOME/.codex}/handoffs/`. Include the goal, workspace, branch and revision, unfinished changes, decisions, checks run, blockers and next concrete action.

Reference files and commits instead of copying logs. Omit credentials and sensitive data. Verify the note exists and return its path.
