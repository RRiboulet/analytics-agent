---
name: benchmark-checklist
description: Design or assess a benchmark, evaluation run or performance comparison.
---

Record the revision, environment, dataset, model and settings, concurrency, cache state and metric definition. Keep the comparison inputs fixed. Identify the limiting resource and separate startup from steady state.

Report the denominator, failed cases, retries, timeouts and variation across runs. Verify summary counts against raw artifacts and spot-check outliers. Distinguish deterministic checks from live results. Avoid attributing a change to one factor when others varied.
