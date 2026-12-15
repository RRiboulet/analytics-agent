# Olist analyst results · 15 December 2026 UTC

The analyst matched the reference result on **24 of 30 cases (80.0%)**.
All 30 completed on the first attempt. Four of the six mismatches occurred
on hard cases.

| Difficulty | Matched | Accuracy |
|---|---:|---:|
| Easy | 10/10 | 100.0% |
| Medium | 10/12 | 83.3% |
| Hard | 4/8 | 50.0% |

Mean latency was **4.761 seconds** across all 30 cases, including mismatches.
Each run made one metadata search, one table listing, one relationship lookup
and one query, for **120 MCP calls**. Timing and counts exclude reference
execution. Call counts measure tool usage and cannot establish provider cost.

## What the judge measures

The [judge](../../../analytics-agent/app/evaluation/judges.py) compares returned
values with those from the benchmark's reference SQL. It ignores column aliases
and column order, tolerates small numeric differences and enforces row order
when the case requires it. The score does not grade the written answer.
A different interpretation can produce a plausible answer and still fail.

## Six mismatches

Comparing the generated queries with the references revealed four value
mismatches and two differences in the number of columns.

| Case | What differed |
|---|---|
| `customers-012` | The analyst counted distinct customer identities per state. The reference counted customer records, so repeat customers can count more than once. |
| `payments-013` | The analyst credited the full order value to each payment type used. The reference credited each type only its share of the payment, divided by the number of orders using that type. Split payments make these definitions differ. |
| `delivery-025` | Mean delivery times differed. The analyst added a delivered-status filter and restricted review scores to 1–5. The reference required a delivery timestamp. The run did not isolate the effect of each filter. |
| `sellers-026` | The analyst returned four columns, including the revenue decline. The reference expected three. The analyst also chose the largest declines before sorting, while the reference ranked declining sellers by first-half revenue. |
| `revenue-028` | For a category with no sales in one year, the analyst returned zero where the reference returned a missing value. The judge distinguishes the two. |
| `reviews-029` | The analyst returned category names alone. The reference also returned each category's average review score. |

The run used [olist_v1.yaml](../../../analytics-agent/data/evaluation/olist_v1.yaml).

## Reproduce the run

Use revision `0d38a45d427633bef4a7efb19570284416a46dec`. Follow the
[run guide](../../../RUNNING.md) to prepare Olist, seed the metadata index
and start MCP. Configure the OpenRouter key privately. From `analytics-agent/`,
run the full dataset with no case filters. This makes paid requests.

```sh
export LLM_PROVIDER=openrouter OPENROUTER_MODEL=deepseek/deepseek-v4.1-flash-1214
export LLM_REASONING_EFFORT=high LLM_MAX_TOKENS=32768 LLM_ANSWER_MAX_TOKENS=16384
export LLM_TIMEOUT_SECONDS=300 AGENT_MAX_ATTEMPTS=5 MAX_ROWS=100
export MANAGER_MAX_ATTEMPTS=2 MANAGER_MAX_PARALLELISM=4
export LANGFUSE_PUBLIC_KEY='' LANGFUSE_SECRET_KEY='' LANGCHAIN_TRACING_V2=false LANGSMITH_TRACING=false
out=$(mktemp -d)
uv run --frozen python -m scripts.run_evaluation --out "$out/analyst"
```

The client requested temperature 0. Hosted outputs and latency can vary.
Check every dataset ID occurs once in `results.json` before using `summary.json`.
Both files update after each case, even if the run later stops.
