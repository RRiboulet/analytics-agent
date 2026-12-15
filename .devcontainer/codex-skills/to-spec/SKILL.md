---
name: to-spec
description: "Turn a conversation, design interview or proposal into a testable Markdown specification."
---

Read applicable project instructions, the current plan and a nearby spec. Verify current behavior against code or a reproducible observation. Separate agreed decisions from assumptions. Ask only about gaps that materially change the contract.

Use the requested destination or the repository convention, falling back to `docs/specs/YYYY-MM-DD-<slug>.md`. Update an existing matching spec in place and preserve unrelated edits.

Cover the objective, current behavior, numbered requirements, non-goals, constraints, interface and data decisions, and open risks. For each requirement include a checkable acceptance criterion, the test boundary and a verification command or manual observation. Include relevant failure cases.

Check coverage and contradictions. Return the path and remaining decisions. Create tickets or start implementation only when requested.
