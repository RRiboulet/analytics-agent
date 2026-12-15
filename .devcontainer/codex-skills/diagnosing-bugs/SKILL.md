---
name: diagnosing-bugs
description: Isolate a failing test, regression or intermittent bug before choosing a fix.
---

Capture the smallest failing command, input and expected result. Separate setup failures from product behavior. For intermittent failures, record the seed, timing and frequency.

Trace the first incorrect value back through the call path. Test a prediction that distinguishes the leading explanation from its closest alternative. Once confirmed, add a regression case at the affected boundary, make the smallest fix and repeat the original reproduction.
