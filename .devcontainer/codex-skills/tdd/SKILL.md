---
name: tdd
description: Develop new behavior in small test-first steps when changing a public contract.
---

Choose one observable example and exercise it through the public interface. Run the focused test first and confirm it fails for the missing behavior. Write enough implementation to pass, then refactor with the test green.

Repeat for important failure paths. Prefer real domain logic and controlled substitutes for external I/O. For a regression, demonstrate the original failure before the fix.
