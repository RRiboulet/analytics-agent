---
name: to-tickets
description: "Split a spec into independently verifiable tickets with stable identifiers and explicit dependencies."
---

Read the spec and nearby tickets. Map each requirement to a small end-to-end outcome. Separate independent behavior from work that truly requires another ticket to land first. Reuse existing tickets and preserve progress.

Follow local conventions. Otherwise write one Markdown file per ticket under the spec’s sibling `tickets/` directory, named `<spec-slug>-01-<outcome>.md`. Use a unique ID such as `search-01`. For new tickets include YAML frontmatter like this.

```yaml
---
id: "search-02"
status: ready
blocked-by: ["search-01"]
---
```

Use an empty list for independent tickets. Include a title, parent spec link, requirement IDs, scope and exclusions, observable acceptance criteria and validation steps. Keep any Markdown status and blocker fields consistent with the YAML.

Verify complete coverage, unique IDs, resolvable dependencies and no cycles. Report the first runnable tickets and potential shared-file conflicts. Keep tickets local unless tracker publication was requested.
