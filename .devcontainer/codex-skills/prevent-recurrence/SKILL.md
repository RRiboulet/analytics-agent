---
name: prevent-recurrence
description: "Turn a recurring defect or repeated correction into a regression check or enforceable invariant."
---

Collect the concrete failures and identify the invariant they share. Find the earliest reliable place to enforce it. Prefer eliminating the invalid state, then a type or schema constraint, then an automated test at the public boundary. For process failures, use the existing validation or CI entry point.

Demonstrate the check fails on the original failure and accepts a legitimate neighboring case. Use a fixture or isolated reproduction to preserve current work. Fix the cause and rerun both cases through the normal project command. Avoid brittle wording checks or broad bans based on one example.

Report the invariant, enforcement location, before and after results, and remaining gaps. If a judgment cannot be automated, document a concrete review example and label it as manual.
