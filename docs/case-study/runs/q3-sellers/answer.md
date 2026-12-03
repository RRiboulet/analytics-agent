# Q3 — seller shortlist: quiet decliners and late/cancellation-prone sellers

Brief quote: *"Which sellers should worry me? … sellers whose sales have been
sliding for months, or who are somehow always in the middle of late or
canceled orders. Give me a shortlist."*

**Entrypoint:** manager CLI (`uv run python -m app.manager --out …`) —
multi-part synthesis question (sales trend + lateness + cancellations per
seller).
**Provider/env:** `LLM_PROVIDER=openrouter`, Olist database up, MCP server on
localhost:8000. `MANAGER_MAX_ATTEMPTS=4` on the retry.

## Result: FAILED AND RECORDED (2 runs)

Run 1 failed inside a sub-analysis: the manager's analyst fan-out
hallucinated a column (`o.order_date`) in a per-seller sales-trend query and
the sub-analysis exhausted its attempts:

> `Error: sub-question 0 (What is the trend in monthly sales for each seller
> over the last six months…): Query failed: column o.order_date does not
> exist`

Run 2 (retry with `MANAGER_MAX_ATTEMPTS=4`) got further — all sub-analyses
executed (34 MCP calls, 16 queries), including lateness and cancellation-rate
comparisons by seller — but the synthesis stage again emitted a report citing
a number (`100.0`) that appears in no evidence result set, and the
groundedness checker refused the report:

> `Error: Report number 100.0 does not appear in any evidence result set or
> task context (groundedness violation).`

CLI logs: `attempt1-cli.txt` (run 1); run 2 output recorded in this file.
No report or evidence was produced for the retry (only the first run's
`evidence.json` fragment exists on disk).

## Verdict: failed-and-recorded

The system could not produce the seller shortlist in this environment. Two
distinct failure modes are visible and honestly recorded: (1) SQL hallucinated
columns in a per-seller trend query at the analyst layer, and (2) ungrounded
numbers at the synthesis layer, correctly caught by the groundedness boundary.
Per task constraints no code was changed to work around either.
