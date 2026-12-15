# Running the Analytics Agent

A quick hands-on guide to running the system. All commands are executed from
the project home:

```bash
cd /workspace/analytics-agent
```

## 1. Prepare the DevContainer

Open the checkout in VSCode and select **Dev Containers: Reopen in Container...**.
Run the commands in this guide inside that container. PostgreSQL starts
automatically at `postgres:5432`. Configure an [LLM provider](#configuration)
before running the analyst, manager or benchmarks.

Rebuild the semantic metadata index (pgvector) whenever the database is
recreated (the script is idempotent, safe to re-run):

```bash
uv run python -m scripts.seed_metadata
```

> Note: the first run downloads the embedding model
> (`BAAI/bge-small-en-v1.5`, fastembed/ONNX) and needs network access.

## 2. Start the MCP server (one terminal)

```bash
uv run python -m app
```

Health check:

```bash
curl --fail http://localhost:8000/ready  # checks database connectivity
curl http://localhost:8000/live     # → {"status":"alive"}
```

## 3. Run the analytics agent (M4)

Ask a single analytical question. The agent discovers schema/metadata, writes
and validates SQL, executes it through the read-only MCP boundary, and answers
grounded in the results:

```bash
uv run python -m app.agent "Which product categories generated the most revenue?"
uv run python -m app.agent --json "How does delivery time relate to review scores?"
```

`--json` prints the full run state (status, attempts, generated SQL, answers).

## 4. Run the autonomous analytics manager

Give it a high-level management request. It decomposes it into ≤4 sub-analyses,
runs each through the analyst agent, and synthesizes a report whose numbers are
all traceable to executed, read-only queries:

```bash
uv run python -m app.manager "Analyze recent sales performance and identify areas that deserve management attention"
```

Options:

```bash
uv run python -m app.manager --json "<request>"            # machine-readable output
uv run python -m app.manager --out /tmp/manager-run "<request>"   # writes report.md + evidence.json
```

## 5. Run the evaluation benchmark (M6)

Measure agent performance against the 30-case `data/evaluation/olist_v1.yaml`
benchmark (deterministic judging against reference SQL result sets):

```bash
uv run python -m scripts.run_evaluation --out /tmp/eval-slice --from 1 --to 10    # cases 1–10
uv run python -m scripts.run_evaluation --case revenue-011 --out /tmp/eval-one     # single case
uv run python -m scripts.run_evaluation --out /tmp/eval-full                       # all 30 cases
```

Writes `summary.json`, per-case `results.json`, and `report.md` into `--out`.

For the six manager scenarios, run the structural evaluation separately.

```bash
uv run python -m scripts.run_manager_evaluation --out /tmp/manager-eval
```

Both benchmarks make live model calls and can incur provider charges.

## 6. Test suite & checks

```bash
uv run pytest
ruff check .
ruff format --check .
```

## Configuration

The DevContainer creates `analytics-agent/.env` from `.env.example` if
the local file is missing. Set provider options in that file or in the
process environment. Environment variables take precedence. Keep the
local file private.

Choose `LLM_PROVIDER` from the following options.

* `llamacpp` (default) uses the local server at `LLM_BASE_URL`.
* `openrouter` uses `OPENROUTER_API_KEY` and `OPENROUTER_MODEL`.
* `opencode` uses `OPENCODE_API_KEY` and `OPENCODE_MODEL`.

Other settings include the following.

* `LANGFUSE_PUBLIC_KEY` / `LANGFUSE_SECRET_KEY`: optional tracing. When set,
  every agent/manager run is exported to Langfuse (cloud by default); tracing
  is fail-open and never blocks a run.
* `AGENT_MAX_ATTEMPTS` / `MANAGER_MAX_ATTEMPTS`: retry budgets.
* `MANAGER_MAX_PARALLELISM`: how many analyst sub-runs the manager runs at
  once (default 4, minimum 1; 1 is the old sequential behavior).

## Notes

* The MCP server (step 2) must be running for steps 3–5.
* The agent/manager take the question as a *positional* argument (quote it).
* The database is strictly read-only from the agent's point of view: every
  query passes through the SQL safety boundary.
* With either hosted model provider or Langfuse Cloud tracing, questions,
  generated SQL, and query results are sent to a third-party SaaS; the
  project accepts this tradeoff for development (see PLAN.md D005/D007).
