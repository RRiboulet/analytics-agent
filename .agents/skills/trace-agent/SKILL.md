---
name: trace-agent
description: "Diagnose analytics-agent analyst or manager runs using progress events, tool counts, retries, evidence and latency."
---

Start from a run ID, case ID or supplied artifact. Work inside the devcontainer from `$(git rev-parse --show-toplevel)/analytics-agent` in the assigned checkout. Prefer existing local evidence. Avoid enabling remote tracing or replaying paid requests without authorization. Langfuse can export questions, SQL and rows. Redact payloads and secrets.

1. Order one run by `seq` as defined in `app/progress.py`. Group nested analyst events by `is_follow_up` and `index`, then `attempt`. A terminal event without an index ends the parent. A stream can stop on a transport exception without a terminal event.
2. Locate the first divergent stage. Follow retrieval, generation, validation, query and answer through `app/agent/graph.py` and `capabilities.py`. For manager runs inspect `app/manager/graph.py`, evidence attribution, follow-ups and synthesis. Use `app/agent/tracing.py` for span interpretation. Missing spans alone cannot prove a stage was skipped.
3. Reconcile retries and tool counts with the case record. Separate wall time from overlapping child durations. Use timestamps or measured durations for latency, never sequence numbers. Distinguish observed failures from hypotheses.
4. Reproduce locally with `uv run --frozen pytest -q tests/test_agent.py tests/test_manager_progress.py tests/test_manager_graph.py`. Report a compact timeline, earliest supported failure, impact and next discriminating check.
