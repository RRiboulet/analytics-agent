---
name: run-evals
description: "Run or compare analytics-agent analyst and manager benchmarks, including case-level regressions and report integrity."
---

Inside the devcontainer, run `cd "$(git rev-parse --show-toplevel)/analytics-agent"` from the assigned checkout. For offline checks run `uv run --frozen pytest -q tests/test_evaluation.py tests/test_manager_evaluation.py`. For a comparison request use existing artifacts first.

## Live runs

Check PostgreSQL, the MCP endpoint, configured model and provider access without printing keys. Check tracing destinations before sending data. Run live calls only within the requested scope and budget. Record revision, model, dataset revision and filters. Choose the requested runner and a fresh output directory for each run.

```bash
out=$(mktemp -d)
uv run --frozen python -m scripts.run_evaluation --case revenue-011 --out "$out/analyst"
uv run --frozen python -m scripts.run_manager_evaluation --case manager-001 --out "$out/manager"
```

These are separate examples. Select IDs from `data/evaluation/olist_v1.yaml` or `manager_v1.yaml`. Omit `--case` for a requested full run. Report the output path.

## Check the evidence

Both runners flush partial reports. Match unique `case_id` values in `results.json` against the requested selection. Reconcile `passed`, `failed_case_ids`, `cases_with_retries` (attempts above one), `avg_latency_seconds` and `total_tool_calls` with `summary.json` and `report.md` using `app/evaluation/report.py`.

Compare like-for-like cases by ID and question. Separate new failures, recoveries and unmatched cases. Inspect `failure_reason`, `comparison_detail` and manager `artifacts/` locally. Report coverage, pass counts, latency and call changes with confounders. Keep raw rows, questions and credentials out of public summaries.
