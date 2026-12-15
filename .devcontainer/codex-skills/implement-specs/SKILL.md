---
name: implement-specs
description: "Coordinate a Codex swarm to implement one or more specs with parallel ticket workers, dependency checks and integrated verification."
---

## Plan the swarm

Read the selected specs, tickets and repository instructions. Record the starting branch, revision and local changes. Keep a coordinator-owned plan with each ticket’s spec, ID, dependencies, owned paths, worker, status and verification. Use a plan tool when available.

Read YAML `id`, `status` and `blocked-by` or legacy Markdown headings, **Status** and **Blocked by**. Qualify IDs by spec. Resolve cross-spec references, duplicated scope, shared contracts and resource conflicts. Verify completed work in the integration checkout. Surface missing dependencies or cycles and continue unaffected work.

## Dispatch

Explicit invocation requests parallel work. Use native Codex agents within the available concurrency limit and permissions. If delegation is unavailable, state that and execute the same plan sequentially. Never claim workers ran without evidence.

Dispatch independent ready tickets together. Serialize conflicting writes, migrations, shared services and tests that mutate the same database. Keep shared contracts and progress files under one owner. A ticket becomes ready only after its prerequisites are integrated and verified.

Give each worker the spec and ticket paths, acceptance criteria, exact working directory, exclusive write scope, checks and return format. Require the $implement workflow, respect concurrent edits and prohibit nested delegation. Workers must stay inside the project’s required environment. Use isolated worktrees when appropriate and visible there. Confirm the baseline includes needed changes. Otherwise assign disjoint paths in the shared checkout. Workers must not reset, stash, publish or modify shared tracking files.

## Integrate

As workers finish, inspect their actual changes and test evidence. Integrate isolated changes individually using reviewed patches or authorized commits. Check for scope drift and run affected tests before unlocking dependents. On failure, return a specific reproduction to the owner or take over after the worker stops. Continue independent tickets.

Preserve failed changes separately. Start overlapping work only from a verified baseline free of the failed changes. If isolation is unavailable, mark the overlapping ticket blocked until the failure is resolved.

Review the complete diff, run the project’s combined checks and reconcile every spec criterion. Report completed, blocked and failed tickets by spec with evidence. Preserve unfinished work. Remove only clean temporary worktrees created for this run after workers stop and their work is retained. Commit, push or open pull requests only when authorized.
