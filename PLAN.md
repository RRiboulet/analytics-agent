# Analytics Agent project plan

## Current status

M0–M8 and Path 1 are complete. The [case study](docs/case-study.md)
links the simulated customer brief to recorded Olist runs, including failures.
See the [run guide](RUNNING.md) for commands. Code paths below are relative
to `analytics-agent/`.

## Path 2 public evaluation

The [analyst](docs/evaluation/2026-12-15/analyst.md) matched 24/30 reference
results and the [manager](docs/evaluation/2026-12-15/manager.md) passed 6/6
structural checks on OpenRouter DeepSeek V4.1 Flash 1214. The reports include
settings, commands, latency, tool counts and failure analysis.

[Application CI](.github/workflows/application.yml) runs Ruff and pytest without
PostgreSQL or hosted inference. Local verification passed with and without
services. The first GitHub-hosted run remains pending.

The [portfolio roadmap](docs/fde-portfolio-roadmap.md) defines the remaining
scope. Paths 5 and 3 follow Path 2, then Path 4 and ongoing Path 6.
Start new milestones only on explicit request.

## Architecture and decisions

### D001–D003. Dataset, database and vector store

PostgreSQL 16 holds the Olist relational dataset and its pgvector metadata
index. This keeps schema discovery and analytics in one database.
`scripts/seed_metadata.py` combines schema information and curated
descriptions with local FastEmbed embeddings. Seeding uses a separate
admin connection outside the analytics workflow.

### D004. Agent orchestration

LangGraph makes state, retries and transitions explicit. The analyst in
`app/agent/` retrieves metadata, generates SQL, validates it, executes it
through MCP and answers from results. Attempts are bounded.

### D005. Observability

Optional Langfuse tracing records workflow steps, model calls and MCP
activity. Telemetry failures must leave analytics available. Langfuse Cloud
can receive questions, metadata, generated SQL and query results. Set
`LANGFUSE_HOST` for a self-hosted instance.

### D006. Database access and security

MCP is the only database interface for analysts and managers. Keep database
credentials out of model context. Preserve both the read-only PostgreSQL
role and SELECT-only validation in `app/sql_safety.py`. The server exposes
schema inspection, bounded queries and metadata search. Changes to query
execution or validation require safety tests.

### D007. Model providers

Discrete model calls keep workflow control in the application. The default
`llamacpp` provider uses a local OpenAI-compatible endpoint. Hosted
`openrouter` and `opencode` providers receive questions, SQL and results.
Reasoning tokens count toward output limits. Check `app/config.py` for
current defaults when reproducing historical measurements.

### D008. Interfaces

Keep MCP tools focused on database capabilities. The CLI and loopback web
app call the analyst and manager directly. The web app streams progress and
evidence over SSE from `POST /api/run`, queues excess requests under
`WEB_MAX_CONCURRENT_RUNS` and supports an optional `WEB_TOKEN`.

### D009. Manager

The manager decomposes a request into up to four analyst runs, inspects
evidence, allows one follow-up round of up to two queries and synthesizes
a report. Hard budgets bound work. A deterministic grounding check can
reject the report. Bounded parallelism (`MANAGER_MAX_PARALLELISM`, default
4) allows hosted calls to overlap while preserving sub-question order and
per-run MCP call attribution.

## Evaluation baseline

The analyst benchmark compares 30 cases against reference SQL results.
The six manager scenarios check structure, budgets and grounding. A
structural pass alone cannot establish business correctness.

### M8 measurements

The serial baseline on 2026-11-16 passed 6/6 manager scenarios with
132 MCP calls over 33 analyst runs and no unattributed calls.

On 2026-11-17 ( `opencode`/`deepseek-v4.1-flash`) the manager passed 6/6
scenarios. Mean latency 355.7 s (median 359.8) vs 366.9 s baseline. MCP calls totaled
145 over 36 analyst runs. Parallel overlap is real and directly measured:
four sub-analyses started within 0.1 s (15/33/67/86 s), the stage cost ~86 s
instead of ~201 s serial (~2.3x), but the end-to-end gain is modest (~3%)
because the wave is bounded by its slowest member and inspect/synthesis stay
serial.

The initial analyst benchmark scored 22/30. Two subsequent runs used
`LLM_REASONING_EFFORT=high` and completed without retries.

* With the original token limits, the analyst passed 24/30 cases
  (10/10 easy, 10/12 medium, 4/8 hard) at about 10 seconds per case.
* With generation and answer limits raised to 32,768 and 16,384 tokens,
  the analyst passed 23/30 cases at 11 seconds per case. No answers were
  truncated. Mismatches included `ELSE 0` versus `NULL`, the choice of
  `DISTINCT` key, month strings versus dates and differing column counts.

The subsequent manager run passed 6/6 scenarios, averaging 398 seconds
per scenario. All six reports passed grounding checks and five used the
follow-up round. Langfuse export remains unverified.
