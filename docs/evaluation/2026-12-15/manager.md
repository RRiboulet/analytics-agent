# Olist manager results · 15 December 2026 UTC

**6 of 6 scenarios passed (100.0%)**. No structural failures occurred.
Mean elapsed time was **90.248 seconds** per scenario, from manager invocation
through report generation and artifact writing. The six runs made **146 MCP calls**.

| Scenario | Structural checks | Seconds | MCP calls |
|---|---|---:|---:|
| manager-001 | Pass | 91.064 | 24 |
| manager-002 | Pass | 66.342 | 24 |
| manager-003 | Pass | 79.374 | 25 |
| manager-004 | Pass | 112.624 | 24 |
| manager-005 | Pass | 47.381 | 24 |
| manager-006 | Pass | 144.706 | 25 |

Only manager-006 required a manager retry. Each scenario used four initial
analyses and two follow-ups. All 146 calls
were attributable to those 36 analyst runs, with 36 metadata searches, 36
table listings, 36 relationship lookups and 38 queries. Tool counts measure
usage. They cannot establish provider spend or explain latency on their own.

## How to interpret a pass

The [structural judge](../../../analytics-agent/app/evaluation/manager_runner.py)
requires a completed report, one to four distinct initial questions, up to two
distinct follow-ups, nonempty evidence without recorded sub-analysis errors
and a successful grounding check. These open-ended scenarios have no reference
answer. A report can meet every check and still use a debatable business
definition or miss an important driver. See the [analyst results](analyst.md)
for examples of how definitions affect measured accuracy.

The run used [manager_v1.yaml](../../../analytics-agent/data/evaluation/manager_v1.yaml).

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
uv run --frozen python -m scripts.run_manager_evaluation --out "$out/manager"
```

The client requested temperature 0. Hosted outputs and latency can vary.
Check every dataset ID occurs once in `results.json` before using `summary.json`.
Both files update after each case, even if the run later stops.
