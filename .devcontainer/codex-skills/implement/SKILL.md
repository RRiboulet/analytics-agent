---
name: implement
description: "Implement a selected ticket or bounded plan and verify its acceptance criteria."
---

Read the ticket, parent spec, repository instructions and current diff. Confirm the working directory and owned scope. Check YAML `blocked-by` and `status` or the Markdown equivalents. Verify prerequisites against actual integrated behavior. If blocked, report the unmet dependency.

Reproduce the starting behavior. For behavior changes use $tdd and for regressions use $diagnosing-bugs. Implement the smallest complete change, preserve unrelated edits and run focused checks. Report a material spec conflict before changing the contract.

Review the diff and map each acceptance criterion to evidence. Keep unverified criteria open. Update local status only where the workflow calls for it. In a swarm, leave shared status and integration to the coordinator. Return changed files, test results and outstanding risks. Commit or publish only as authorized.
