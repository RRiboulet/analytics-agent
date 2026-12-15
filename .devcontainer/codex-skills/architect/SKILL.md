---
name: architect
description: "Compare designs before introducing a module, moving responsibility across interfaces or changing state ownership."
---

Trace a representative request from caller to side effect. Identify the current contract, who owns each state transition, and one concrete pressure the design must address. Check the project plan for decisions already settled.

Sketch two plausible interfaces, including an incremental extension when viable. Walk the same success and failure through both. Compare caller complexity, duplicated knowledge, compatibility, testability and migration cost. Remove pass-through layers that hide no decision.

Recommend one option with a small interface example, state owner, main trade-off, verification strategy and first reversible step. State what evidence would change the recommendation. For a design-only request, stop at the recommendation.
