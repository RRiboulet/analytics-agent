---
name: implement-spec
description: "Implement one spec in dependency order, checking each ticket and the integrated result."
---

Read the spec and only its related tickets. Match by spec link, ID prefix or explicit user selection. If no tickets exist, derive a working checklist from the acceptance criteria. Avoid creating tracker items or planning files unless requested.

Build the dependency graph from YAML or Markdown status and blocker fields. Resolve ambiguous IDs, missing prerequisites and cycles before affected work. Verify completed items against the checkout, since ticket status may be stale.

Work through ready items in dependency order using the $implement workflow. Keep changes in the current checkout unless isolation was requested. Track progress and rerun affected checks after each integration. If blocked, continue independent work. For a requested swarm follow $implement-specs even for a single spec.

Review the combined diff with $review-change and verify the spec with $prove-it-works. Report each requirement as verified, failed or blocked, with evidence and remaining work.
