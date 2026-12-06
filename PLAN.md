# Analytics Agent V2: Project Plan

## 1. Vision
Upgrade the current MCP + PostgreSQL demo into a reproducible, portfolio-quality **autonomous analytics system**.

The system should eventually allow a user to ask high-level analytical questions about a realistic relational dataset.

The agent should:
1. Understand the analytical task.
2. Discover relevant database metadata.
3. Generate appropriate SQL.
4. Validate the SQL.
5. Execute the query through MCP.
6. Inspect the results.
7. Recover from errors or insufficient queries.
8. Iterate until the task is solved or the attempt limit is reached.
9. Produce an evidence-based analytical answer.
10. Expose the complete workflow through observability and evaluation tooling.

The long-term goal is an **Autonomous Analytics Manager**, but V2 should first establish a reliable evidence-driven analytics agent.

---

# 2. Current V1

The current project contains (under the `analytics-agent/` project home; `AGENTS.md`/`PLAN.md` live at the repo root `/workspace`):

```text
app/
├── config.py
├── data_sources/
│   └── postgres.py
├── middleware.py
├── server.py
├── sql_safety.py
└── tools/
    ├── describe_factory_table.py
    ├── list_factory_tables.py
    ├── query_factory_data.py
    └── registry.py

db/
└── init/
    ├── 01_schema.sql
    ├── 02_seed.sql
    └── 03_readonly_role.sql

tests/
├── test_factory_tools.py
├── test_middleware.py
└── test_sql_safety.py
```

The existing MCP server currently provides:

* `list_tables`
* `describe_table`
* `query`

The query capability already has a read-only SQL safety boundary.
PostgreSQL is currently run through Docker Compose.
The project uses Python 3.13 and `uv`.
The existing implementation and tests should be preserved and evolved rather than unnecessarily rewritten.

---

# 3. V2 Target Architecture

The target architecture is:

```text
        provider-agnostic LLM layer
   (llamacpp / openrouter / opencode, D007)
                        |
                        v
                  LangGraph Agent
                        |
                MCP capabilities
                        |
          +-------------+-------------+
          |             |             |
          v             v             v
      Schema        Metadata        Query
     discovery      retrieval     execution
          |             |             |
          +-------------+-------------+
                        |
                        v
                   PostgreSQL
                 /            \
                /              \
        analytical data      pgvector
                              metadata
```

Langfuse provides observability across the agent workflow (D005).
The LLM should not be expected to memorize the database schema.
Database knowledge should be discovered through metadata retrieval and MCP capabilities.

---

# 4. Dataset

Use the **Olist Brazilian E-Commerce dataset** as the primary V2 dataset.

The dataset is preferred because it provides a realistic relational structure involving concepts such as:
* customers
* orders
* order items
* products
* sellers
* payments
* reviews
* geolocation

The final database should feel like a realistic analytical database rather than a toy dataset.
The ingestion process must be reproducible.
A fresh environment should be able to initialize the database using version-controlled SQL/scripts and documented source data.

---

# 5. Database

PostgreSQL remains the source of truth for analytical data.

The database should contain:
* realistic relational tables
* primary keys
* foreign keys
* appropriate data types
* indexes where justified
* useful timestamps
* numerical measures
* meaningful relationships

Database initialization should remain reproducible through Docker Compose and version-controlled initialization/migration/seed scripts.
The exact final schema should be determined after inspecting and transforming the source dataset.
Do not introduce unnecessary database abstractions.

---

# 6. pgvector Metadata Layer

pgvector is used for **semantic retrieval of database metadata**, not for storing the analytical dataset.

Metadata should capture information such as:
* table descriptions
* column descriptions
* data types
* business meaning
* relationships
* foreign keys
* useful sample values where appropriate

Metadata documents should have embeddings stored in PostgreSQL using pgvector.
The agent should be able to retrieve relevant metadata from a natural-language question.

Example:

```text
Question:
"Which product categories generated the most revenue?"

Metadata retrieval:
    -> order_items
    -> products
    -> category information
    -> relevant monetary columns
```

The complete database schema should not be blindly inserted into every LLM prompt.

---

# 7. MCP Layer

MCP is the capability boundary between the LangGraph agent and PostgreSQL.

Existing capabilities:
```text
list_tables
describe_table
query
```

These should remain.

Potential future capabilities include:
```text
search_metadata
get_relationships
get_table_statistics
get_sample_rows
get_column_statistics
```

These are candidates, not mandatory requirements.
Add capabilities when they are justified by the analytics workflow.
MCP tools should provide database capabilities and should not contain agent-specific reasoning or orchestration.
The existing read-only SQL boundary must remain enforced.

---

# 8. LangGraph Agent

The first agent version should use a relatively simple stateful workflow.

Target workflow:

```text
User Question
      |
      v
Understand Question
      |
      v
Retrieve Relevant Metadata
      |
      v
Generate SQL
      |
      v
Validate SQL
      |
      +-------- invalid/error --------+
      |                               |
      |                               v
      |                         Regenerate SQL
      |                               |
      +-------------------------------+
      |
      v
Execute SQL
      |
      v
Analyze Results
      |
      v
Final Answer
```

The graph should use explicit state.

State should contain information such as:
* user question
* retrieved metadata
* relevant tables
* generated SQL
* validation result
* SQL error
* query result
* analysis
* final answer
* iteration count
* current workflow status

The agent must be iterative.

It should be able to recover from:
* SQL syntax errors
* incorrect table/column selection
* query execution errors
* empty or clearly insufficient results

The graph must have a maximum attempt/iteration limit to prevent infinite loops.
The agent should never fabricate database results.
All numerical and analytical conclusions must be grounded in actual query results.

---

# 9. Agent Status

The workflow should expose an explicit status so that the current state of an agent run can be understood.

Potential states include:
```text
planning
retrieving_metadata
generating_sql
validating_sql
executing_sql
analyzing_results
retrying
completed
failed
```

The exact implementation should follow the needs of the LangGraph state model.
This status will also be useful for observability and future user interfaces.

---

# 10. Observability

The agent workflow is instrumented with **Langfuse** (D005, superseding the
original LangSmith direction). Observability is a core feature, not an
optional addition, and tracing is fail-open: runs are never gated on telemetry.

Deployment is Langfuse Cloud by default; the self-hosted hatch is a
`LANGFUSE_HOST` change with no code change. Traces cover complete agent and
manager runs: LangGraph nodes, LLM calls, metadata retrieval, MCP tool calls,
generated SQL, errors, retries and final answers (M5).

---

# 11. Evaluation

Create a reproducible evaluation dataset of analytical questions.
The evaluation set should eventually contain approximately 30–100 questions of increasing difficulty.

Examples:

```text
Which product categories generated the most revenue?

Which states have the highest average order value?

How does delivery time relate to review scores?

Which sellers have declining sales?

What are the busiest purchasing periods?

Identify unusual changes in revenue.

Compare sales performance between two time periods.

Analyze recent sales performance and identify areas
that deserve management attention.
```

Evaluation should consider:

* SQL correctness
* relevant table selection
* numerical correctness
* final answer correctness
* unnecessary tool calls
* retry behavior
* failure rate
* latency where practical

Tracing is provided by Langfuse (D005); evaluation runs through the
deterministic harness with reference-SQL judging (M6).

---

# 12. Security

The agent is an analytics system and should be read-only.
The existing SQL safety boundary is a critical security property.

The agent must not be able to:
```text
INSERT
UPDATE
DELETE
DROP
ALTER
TRUNCATE
```

or otherwise mutate the database through the analytics MCP interface.
Database credentials and direct PostgreSQL implementation details should remain outside the agent reasoning layer.

---

# 13. Milestones (M0–M8, all complete)

## M0: Architecture Discovery

Inspected the existing V1 implementation and documented the current
architecture, reusable components, required refactoring, database/MCP
assumptions, risks and the proposed V2 implementation sequence. No
implementation changes were made.

## M1: Realistic Database

Built the reproducible Olist relational dataset: source CSVs in `data/olist/`,
realistic schema + server-side `COPY` load in `db/init/01_schema.sql` /
`02_load.sql` (PKs, FKs, CHECKs, justified indexes), Docker Compose
integration, and static + live-DB tests. Verified: a fresh
`docker compose down -v && up -d postgres` initializes all 9 tables with row
counts matching every source CSV, zero orphan FK rows, the read-only role
denies writes, and the full MCP path works against Olist data.

Key decisions: `data/` (source CSVs) vs `db/init/` (schema + load SQL) role
separation; `geolocation` kept as a dimensional lookup without a natural key;
missing translation entries added as a documented `INSERT` in `02_load.sql`;
zip codes as `TEXT` (leading zeros), money as `NUMERIC(10,2)`, timestamps as
`TIMESTAMP`. Hardening: DB integration tests retry the connection before
skipping and assert `InsufficientPrivilegeError` for write denial;
`02_load.sql` runs `ANALYZE` so fresh databases have planner statistics.

Tool rename (user-requested, M2-aligned): MCP tools renamed to generic
discovery names (`list_factory_tables` → `list_tables`,
`describe_factory_table` → `describe_table`, `query_factory_data` → `query`);
the database and roles were renamed to match the dataset (db `factory` →
`olist`, roles `factory_admin`/`factory_readonly` →
`olist_admin`/`olist_readonly`; the read-only role is `olist_readonly`,
created by `db/init/03_readonly_role.sql`; volume `factory-postgres` →
`olist-postgres`; server name `mcp-analytics-demo`). `query` surfaces real
SQL execution errors (missing column/table) instead of masking them as an
unavailable database, while genuine infrastructure failures keep the generic
message, so the agent can self-correct. The SQL safety layer accepts CTE
queries: the gate checks the DML/Keyword/CTE family explicitly and still
verifies the actual leading word, so quoted identifiers named `with` remain
rejected and multi-statement/mutation guards are unchanged.

## M2: MCP Analytics Capabilities

Added four read-only tools: `get_relationships` (FK graph via
`pg_constraint`), `get_sample_rows` (bounded; table/column validated against
`information_schema` then identifier-quoted), `get_table_statistics` (exact
`COUNT(*)` per table, single `UNION ALL`) and `get_column_statistics` (rows,
distinct non-null, nulls, min/max, type). Tool count 3 → 7; unit + live-DB
tests; new modules at 100% line/branch coverage. Fixed a shared serializer
gap in `app/middleware.py`: `date`/`datetime`/`time` values now serialize as
ISO-8601 strings (previously broke `query` for timestamp-bearing results).

## M3: Metadata + pgvector

Semantic metadata retrieval: Postgres image switched to
`pgvector/pgvector:pg16`; `db/init/04_metadata.sql` creates `metadata_documents`
(`vector(384)`, HNSW cosine index, SELECT granted to `olist_readonly`);
curated `app/metadata_seed.json` plus auto-generated schema facts build one
self-contained document per table/column/relationship; fastembed
`BAAI/bge-small-en-v1.5` embedder (fully local, deterministic); read-only
`search_metadata(question, top_k)` MCP tool (tool count 7 → 8);
`scripts/seed_metadata.py` for reproducible admin-role seeding.
`metadata_documents` is excluded from every analytics tool (schema stays at
9 tables). Live DB: the revenue question retrieves order_items /
product-category joins in the top hits.

## M4: First LangGraph Agent

Standalone agent in `app/agent/` consuming the MCP server through the
read-only boundary (D006): explicit `AgentState`/`AgentStatus`; LangGraph
graph (understand → retrieve metadata → generate SQL → validate → execute →
analyze → answer) with bounded `AGENT_MAX_ATTEMPTS` retries that feed the
prior validation/execution error back to the model; config-driven
OpenAI-compatible LLM client (D007) plus a deterministic `FakeLLM`; MCP
access via `langchain-mcp-adapters` that raises (never fabricates) on total
transport failure; fail-open Langfuse tracer (D005); CLI
`python -m app.agent` + `run()`. D008: agent-as-MCP-tool deferred to M7.
Hardening: LLM failures raise a typed `LLMError` and recover exactly like
SQL errors; defaults tuned to the reference local model
(`LLM_TIMEOUT_SECONDS=300`, separate `LLM_ANSWER_MAX_TOKENS`).

## M5: Observability (Langfuse)

Full-graph traces (D005): `run_config(question)` builds callbacks + tags +
trace metadata; both `LANGFUSE_PUBLIC_KEY` and `LANGFUSE_SECRET_KEY` required
to enable; tracer setup failure is fail-open. LLM calls run as named nested
runnables (`generate_sql` / `generate_answer`) so prompt-in/completion-out
appear under the graph nodes; MCP tool calls captured via langchain-core
callback propagation; entrypoint flushes after every run, including failed
ones. Hardening: degraded retrieval is visible (`AgentState.retrieval_errors`
records `valid=false` tool results); a broken schema discovery
(`list_tables`/`get_relationships`) retries and ends the run as `failed` when
persistent, while a `search_metadata` failure alone degrades the run to
schema-only retrieval without failing it. Verified with a spy-callback
harness; end-to-end export against a live Langfuse server remains a manual
step (tracer is fail-open and never gates a run).

## M6: Evaluation

Deterministic benchmark harness. Core decision: ground truth = reference SQL
+ its result set, not reference prose; judging is fully deterministic (no LLM
in the judging path). 30 cases (10 easy / 12 medium / 8 hard) in
`data/evaluation/olist_v1.yaml`, each pairing a question with version-
controlled reference SQL (validated through the read-only safety layer at
load time and bounded like agent SQL, ≤100 rows). `compare_result_sets`
judges value multisets per row with 1e-6 relative numeric tolerance,
order-insensitive unless `ordered: true`, alias-agnostic and type-strict;
`referenced_tables` gives a word-boundary relevance diagnostic.
`EvaluationRunner` reuses `_run_question` so every case is a genuine agent
run; a `CountingCapabilities` wrapper records per-tool call counts;
`scripts/run_evaluation.py` writes `summary.json`/`results.json`/`report.md`,
flushing after every case. Tests cover dataset validation, comparison
semantics, runner behavior and report math.

## M7: Autonomous Analytics Manager

The manager composes analyst runs; it never touches the database itself
(D009): fixed pipeline decompose → sub-analyses → inspect/follow-up →
synthesize on top of `app/agent/` (unchanged). Every evidence item is a full
grounded, read-only, individually traced analyst run.

* M7.1 (groundwork): `ManagerState`, `EvidenceRecord`, decompose call +
  deterministic validation (non-empty, deduped, ≤4 sub-questions; table
  names as the only schema hint).
* M7.2 (orchestration graph): sequential sub-analyses; a failing
  sub-analysis is recorded and the run continues; only all-failing fails
  the manager; transient `LLMError` retries are bounded.
* M7.3 (synthesis): grounded report + deterministic groundedness gate
  outside the LLM path; a violation fails the run and never ships a
  fabricated report. Tolerance calibrated to 0.5% relative OR a ±10 absolute
  floor with a same-sign guard (the M6 1e-6 rule rejected legitimate
  rounding by small models and hid the real signal); the rejected report
  text is kept in `report_attempt` so failures are inspectable without
  Langfuse.
* M7.4 (surface + observability): `run_manager()` + CLI with optional
  `--out` (`report.md`/`evidence.json`); one shared capabilities instance
  and one `ManagerLLMClient` for manager calls + analyst sub-runs; nested
  Langfuse traces (manager run → analyst sub-runs → nodes).
* M7.5 (inspect node): the model may request at most one follow-up round
  (≤2 queries), deterministically parsed; on budget exhaustion or unusable
  output the stage degrades to no follow-up and never fails a run that
  already holds grounded evidence; follow-up evidence feeds the groundedness
  check.
* M7.6 (management-level evaluation in the M6 harness): 6 scenarios in
  `data/evaluation/manager_v1.yaml` graded structurally (decomposition
  validity, follow-up budget, groundedness, completion), with real MCP
  call-count accounting via a `CountingCapabilities` at the composition
  root. Measured 2026-11-16 on `opencode`/`deepseek-v4.1-flash`: 6/6
  scenarios structurally pass; 132 MCP calls over 33 analyst runs = 4.00
  calls/run; mean latency 366.9 s per scenario.

## M8: Demonstrable surface + parallel manager

Spec: `docs/specs/2026-11-17-m8-parallel-manager-and-web-surface.md` (work
split into nine tickets). Delivered: bounded parallel sub-analyses and the
follow-up round under `MANAGER_MAX_PARALLELISM` (default 4) with per-run MCP
call counting replacing snapshot/delta attribution; an additive progress
event vocabulary (`app/progress.py`, fail-open, no-sink path free); the
loopback web surface (`app/web/`): one page, `POST /api/run` streaming SSE
progress and a final payload with evidence records, elapsed time and real
call counts, analyst + manager modes, a `WEB_MAX_CONCURRENT_RUNS` queue with
an explicit `queued` frame, optional `WEB_TOKEN`; MCP server concurrency
readiness (`DB_POOL_MAX_SIZE`, metadata embedding off the event loop behind
a cancellation-safe thread guard). Two adversarial review rounds folded in.

Measured (2026-11-17, `opencode`/`deepseek-v4.1-flash`): manager 6/6
scenarios; mean latency 355.7 s (median 359.8) vs 366.9 s baseline; MCP calls
145 over 36 analyst runs. Parallel overlap is real and directly measured:
four sub-analyses started within 0.1 s (15/33/67/86 s), the stage cost ~86 s
instead of ~201 s serial (~2.3x), but the end-to-end gain is modest (~3%)
because the wave is bounded by its slowest member and inspect/synthesis stay
serial. The analyst benchmark was first recorded at 22/30. Live
hosted-model validation with `LLM_REASONING_EFFORT=high` and the token caps
raised to 32768/16384 then closed the manual steps M4/M6/M7 left open:
analyst benchmark 24/30 at the original caps and 23/30 after the cap fix
(0 truncation failures; the old 512-token answer cap had killed two hard
cases), 0 retries, ~10–11 s/case, all failures genuine result-set
mismatches; manager benchmark 6/6, avg 398 s/scenario, grounded reports
with bounded follow-ups. Langfuse export remains unverified (keys unset,
tracer fail-open).
---

# 14. Architectural Principles

The following principles should guide implementation:

1. Prefer simple architecture over premature abstraction.
2. Preserve working V1 functionality.
3. Keep PostgreSQL independent from the agent.
4. Keep MCP as the database capability boundary.
5. Keep pgvector focused on metadata retrieval.
6. Keep LangGraph responsible for agent state and orchestration.
7. Keep Langfuse responsible for observability; evaluation runs through the
   deterministic harness.
8. Keep SQL execution read-only.
9. Ground analytical conclusions in database evidence.
10. Make the entire project reproducible.
11. Add complexity only when it solves a demonstrated problem.
12. Prefer independently testable components.
13. Do not implement future milestones prematurely.

---

# 15. Decisions

### D001: Dataset

Decision: Use the Olist Brazilian E-Commerce dataset.

Reason: It provides a realistic multi-table relational domain suitable for analytical queries and agent-driven schema discovery.

### D002: Database

Decision: PostgreSQL remains the primary analytical database.

Reason: It is already part of V1 and provides the relational and SQL capabilities required by the project.

### D003: Vector Store

Decision: Use pgvector inside PostgreSQL.

Reason: Metadata can remain close to the database while avoiding an unnecessary second infrastructure dependency.

### D004: Agent Orchestration

Decision: Use LangGraph.

Reason: The analytics workflow requires explicit state, controlled iteration, retries and observable transitions.

### D005: Observability

Decision: Langfuse as the V2 tracer, in the original LangSmith direction.

Reason: Agent traces, tool calls, failures and evaluation are core to
understanding and improving the system. LangSmith's free developer tier requires
an account/API key; Langfuse is self-hostable at no cost and integrates with
LangGraph via a langchain callback. The M4 tracer is fail-open so runs are never
gated on telemetry.

Current deployment (updated during M5): **Langfuse Cloud** (`https://cloud.langfuse.com`,
free tier). Consequence: trace payloads (analytical questions, retrieved
metadata, generated SQL and Olist query results) are sent to Langfuse's SaaS.
This is accepted for development; if that ever becomes unacceptable, the same
tracer points at a self-hosted Langfuse instance by changing `LANGFUSE_HOST`,
no code change needed.
### D006: Agent Database Access

Decision: Database access occurs through MCP.

Reason: MCP provides a clear capability and security boundary between the agent and PostgreSQL.


### D007: Agent LLM

Decision: local OpenAI-compatible LLM (llama.cpp/Ollama), configured by env.

Reason: the agent's SQL generation/analysis steps use a discrete-model-call
pattern (no open tool-calling loop within the model) for determinism; the served
model is ``gemma-4`` (matching the llama.cpp ``--alias``) over ``LLM_BASE_URL``.

Amendment: ``LLM_PROVIDER`` (default ``llamacpp``) additionally selects the
hosted **OpenRouter** API (``OPENROUTER_API_KEY``/``OPENROUTER_MODEL``,
OpenAI-compatible, bearer-authenticated) as an alternative backend; both
configurations coexist in ``.env``. Trade-off accepted for development: with
``openrouter``, questions, generated SQL and query results are sent to a
third-party SaaS (analogous to D005's Langfuse Cloud tradeoff); switching back
to the fully local path is a one-line env change.

Second amendment (hosted reasoning models): ``LLM_REASONING_EFFORT``
(``low``/``medium``/``high``/``max``, unset by default) adds the OpenAI-compatible
``reasoning_effort`` field to every call; unset keeps the local request shape
unchanged. Reasoning tokens are billed against ``LLM_MAX_TOKENS`` /
``LLM_ANSWER_MAX_TOKENS``, so ``high`` needs headroom above the thinking
budget: a 512-token answer cap truncates a high-effort call to an empty
completion, so the defaults are now 16384 (generation) and 8192 (answer). An
empty completion raises a typed ``LLMError`` naming the truncation instead of
returning ``""``. The ``opencode`` model default moved from the upstream-
deprecated ``kimi-k2.6`` to ``deepseek-v4.1-flash``.

### D008: Agent Tool Surface (M4)

Decision: no agent-as-MCP tool in M4; expose the agent via CLI + ``run()`` only.

Reason: keep the MCP server tool-only; converting the agent into an MCP tool is a
more autonomous capability best placed in M7.

### D009: Autonomous Analytics Manager (M7)

Decision: fixed-pipeline manager composed of discrete model calls, on top of
the M4 analyst agent, with the following locked parameters:

1. **Loop style**: fixed pipeline (decompose → sub-analyses → follow-up →
   synthesize), extending D007's discrete-call pattern. No tool-calling loop
   (chosen for determinism and local-model reliability.
2. **Budgets** (hard caps in state, not prompt suggestions): ≤4 sub-analyses
   per request; ≤1 follow-up round with ≤2 queries (Stage B).
3. **Surface**: CLI + `run()` only (matches M4/M6 practice); D008
   (agent-as-MCP-tool) stays deferred.
4. **Model strategy**: local model acceptable (observed ~17 tok/s ≈ 5–15 min
   per management request); sub-analyses run sequentially (the model server
   is the bottleneck; parallelism buys nothing and adds failure modes).
5. **Report**: human-readable prose generated by the agent, grounded only in
   evidence records; markdown/json artifacts via optional `--out`. The
   groundedness check is deterministic and outside the LLM path.

Reason: the manager must work reliably with local models; a fixed pipeline
with hard budgets bounds latency and failure modes, and grounding the report
in recorded analyst-run evidence preserves the "never fabricate" property at
the management level.

**Amendment (M8, 2026-11-17): parameter 4, the sequential rule.** Sub-analyses
(and the single follow-up round) now run as bounded parallel fan-out, capped by
`MANAGER_MAX_PARALLELISM` (default 4); evidence stays ordered by sub-question,
and per-run call counting replaced the snapshot/delta attribution that was only
exact while runs were serial. Reason: the manager is what a visitor watches, and
the M7.6 assumption ("the model server is the bottleneck; parallelism buys
nothing") holds only for a single-process local server; on a hosted provider
the four runs overlap (measured: 4 sub-analyses 15/33/67/86 s, stage ~86 s
instead of ~201 s serial). The end-to-end gain is modest because the wave is
bounded by its slowest member and the manager's own stages stay serial; that
is recorded in M8 rather than claimed away. Parameters 1, 2, 3 and 5 stand: the
pipeline shape, the hard caps, the CLI/`run()` surface (now also a loopback web
surface, which composes the same entrypoints) and the groundedness gate are
unchanged.

---

# 16. Open Questions

These should be resolved during implementation rather than prematurely.

* Which embedding model should be used?
* How should metadata documents be chunked?
* Which metadata should be generated automatically versus manually curated?
* Which MCP capabilities are actually required beyond the existing three?
* How should SQL validation be divided between the MCP safety layer and agent workflow?
* How should query results be represented in LangGraph state?

---

# 17. Current Status

Current milestone:

**M8: Demonstrable surface + parallel manager** (complete; see the M8 section
above for the design, the measurements and their limits)

Completed:

* [x] MCP server
* [x] PostgreSQL Docker environment
* [x] `list_tables`
* [x] `describe_table`
* [x] `query`
* [x] SELECT-only SQL safety boundary
* [x] MCP tests
* [x] Docker-based database initialization
* [x] Inspect existing repository
* [x] Confirm V1 architecture
* [x] Design Olist database migration
* [x] **M1: Reproducible realistic (Olist) database**
* [x] **M2: MCP analytics capabilities**: `get_relationships`, `get_sample_rows`, `get_table_statistics`, `get_column_statistics`
* [x] **M3: Metadata + pgvector**: metadata docs, embeddings (fastembed), pgvector storage, `search_metadata`, seeding
* [x] **M4: First LangGraph agent**: standalone `app/agent/`, read-only MCP boundary, retry recovery, bounded attempts, Langfuse fail-open tracing.
* [x] **M5: Observability (Langfuse)**: end-to-end run traces, nodes/state, LLM calls, MCP tool calls, retries, final answer; fail-open, flush-on-exit.
* [x] **M6: Evaluation**: 30-case benchmark (`data/evaluation/olist_v1.yaml`), deterministic reference-SQL judging, `app/evaluation/` (dataset/judges/runner/report), `scripts/run_evaluation.py` CLI with JSON + markdown reports.
* [x] **M7.1: Manager groundwork**: `app/manager/`, state, evidence records, decompose + validation (≤4 sub-questions).
* [x] **M7.2: Manager orchestration**: decompose → sequential sub-analyses → evidence; bounded retry; all-failed fails.
* [x] **M7.3: Synthesis**: grounded report + deterministic groundedness check; never ship a fabricated report.
* [x] **M7.4: Manager surface + observability**: `run_manager()` + CLI + `--out`, one shared capabilities/LLM client, nested Langfuse traces.
* [x] **M7.5: Inspect node**: one bounded follow-up round (≤1 round, ≤2 queries) decided by the model and validated deterministically; degrades (never fails) on budget exhaustion/unusable output; follow-up evidence flows into synthesis grounding.
* [x] **M7.6: Management-level evaluation extension**: structural grading (decomposition validity, follow-up budget, groundedness, completion, per-sub-analysis errors) for management scenarios in the M6 harness; `app/evaluation/manager_dataset.py`, `manager_runner.py`, `scripts/run_manager_evaluation.py`, `data/evaluation/manager_v1.yaml` (6 scenarios); tests; committed on `dev`. Cost is measured, not estimated: the benchmark reports real MCP tool calls per case, per scenario and per analyst sub-run (a delegating `CountingCapabilities` installed at the manager composition root, attributed around each analyst run), so a management request's price is visible in `results.json` and `evidence.json`.
  * **Measured (2026-11-16, `opencode`/`deepseek-v4.1-flash`):** 6/6 scenarios structurally pass; 132 MCP calls over 33 analyst runs = 4.00 calls per run, every scenario exactly 4.00; 0 unattributed calls (per-record sums equal run totals); run-level shape 12 calls (3 runs, no follow-up) to 24 calls (6 runs, both follow-up cap reached); mean latency 366.9s per scenario, whole benchmark ≈ 39 min. The flat 4.00 rate means the analyst's schema discovery is fixed-cost, so a scenario's price tracks its analyst-run count (the follow-up round costs exactly one more analyst run).
* [x] **M7 Stage A wrap-up**: first live end-to-end manager run against the real LLM (manual); decompose quality and groundedness false positives assessed, then mitigated with stricter extraction + correction retry.
* [x] **M8: Demonstrable surface + parallel manager**: nine tickets, spec in `docs/specs/2026-11-17-m8-parallel-manager-and-web-surface.md`:
  * M8.1: MCP server concurrency readiness (`DB_POOL_MAX_SIZE`; embedding off the event loop behind a cancellation-safe thread guard).
  * M8.2: Analyst progress events (`app/progress.py`, fail-open, no-sink path free).
  * M8.3: Parallel sub-analyses (`MANAGER_MAX_PARALLELISM`, default 4) with exact per-run call attribution; the "settle then re-raise" rule keeps a crash clean.
  * M8.4: Manager pipeline events on one ordered sequence (child emitters), including degraded-inspect and groundedness verdicts.
  * M8.5 (Loopback web surface): `POST /api/run` → SSE → final payload with evidence rows, elapsed time and real call counts; `python -m app.web --check`.
  * M8.6: Live pipeline rendering (evidence cards with SQL/rows/answer, follow-up round, verdicts, rejected report shown as rejected).
  * M8.7 (Analyst mode): one question answers inside the same page and stream.
  * M8.8: Bounded concurrency with an explicit `queued` frame; slots released on success, failure, raise and disconnect.
  * M8.9: Measurements recorded above, D009 amended, READMEs updated.
  * Two adversarial review rounds folded in (see the M8 section).
* [x] **Live validation with a hosted reasoning model** (closes the manual steps M4/M6/M7 left open): `LLM_PROVIDER=opencode`, `OPENCODE_MODEL=deepseek-v4.1-flash`, `LLM_REASONING_EFFORT=high`: all 30 analyst cases executed, 24 passed (80%; easy 10/10, medium 10/12, hard 4/8), 0 retries, ~10 s/case, all 6 failures genuine result-set mismatches (no harness errors); one management request completed end-to-end with a grounded report and a single bounded follow-up round (~13 min). Langfuse export remains unverified (keys unset, tracer fail-open).
  Follow-up measured with the token caps raised to 32768/16384 (`LLM_REASONING_EFFORT=high`): analyst benchmark 23/30, **0 truncation failures** (the old 512-token answer cap had killed two hard cases outright; one answer step legitimately generated 10550 tokens), 0 retries, 11 s/case. Remaining failures are query-semantics and type-strictness mismatches (`ELSE 0` vs `NULL`, `DISTINCT` key, month string vs date, column count), not limits. The M7.6 manager benchmark then ran **6/6 passed**, 0 retries, avg 398 s/scenario: every scenario produced a structurally valid decomposition (3-4 sub-questions), 0 sub-analysis errors, 0 follow-up errors, and a grounded report (5 of 6 also triggered the bounded follow-up round, e.g. re-checking the Sep-Oct 2018 data cut-off before concluding a decline).

Next:

No staged deliverables remain open. Optional follow-up work: broader live
manager evaluation coverage, prompt tuning, a run-history store for the web
surface, and token/dollar accounting (neither exists today; the surface shows
elapsed time and MCP calls only). No new milestone should be implemented without
an explicit request.
# 18. Portfolio Objective: FDE Roadmap

The project has a second, explicit purpose: serve as hiring evidence for
Forward Deployed Engineer (FDE) roles in Europe within 6–12 months. The full
roadmap (researched European job-market requirements, six transformation
paths, sequencing, and a ground alignment task) lives in
`docs/fde-portfolio-roadmap.md`, which is the source of truth for the
portfolio objective.

Grilling (2026-12-03): the roadmap scope is locked (25-question session), all
six paths are kept, and the ground alignment task has been executed: the
LangSmith/Gemma drift in this file was reconciled (§3, §10, §11, §14), the
milestone logs compressed, and the security inventory + provider facts
recorded in `docs/fde-portfolio-roadmap.md` §5.

Locked per-path scope:

* Path 1: simulated customer deployment framing; Path 2: public eval story
  (dated committed benchmark reports with a reproduction command; CI runs the
  deterministic suite only; minimal GitHub Actions: `ruff check` +
  `uv run pytest`, DB integration tests self-skip).
* Path 3 (pragmatic hardening): structured audit logging + app container +
  Terraform/LocalStack deployment; static token documented as the upgrade
  path to OIDC; full OIDC explicitly out of scope. LocalStack only for now;
  no live deployment until applications go out.
* Path 4: arbitrary-CSV auto-onboarding reachable from both a one-command
  `onboard` CLI and an upload view in the React SPA; single active
  onboarded-dataset slot (Olist stays the built-in default); ingestion is a
  separate validated write path that never executes user SQL (the
  SELECT-only safety layer and its tests remain untouched); validated
  against one curated EU-flavored second dataset committed as a fixture.
* Path 5: Vite + React + TypeScript SPA replacing the static HTML page,
  consuming the existing `/api/run` SSE contract, built assets served from
  the same FastAPI app (single container).
* Path 6: the junior-adjacent-role strategy (Deployment Strategist /
  Solutions Engineer / Frontier Academy) is dropped entirely; public
  write-up (fictional Olist brief + one fully anonymized real production
  write-up) + direct mid-level FDE applications to the researched employers.

Sequencing: 1+2 → 5+3 → 4 → 6 ongoing. Positioning decisions: direct
mid-level applications, remote-first English (+ French acceptable), Mistral
Paris prime target; ~12 h/week; public GitHub mirror + case-study blog after
a secrets audit. A `mistral` provider following the existing provider
pattern is part of the locked work list.

Path 1 is delivered: the simulated customer deployment (fictional customer
Tucano Comércio S.A.) shipped 2026-12-06, merged via PRs #22/#23 (customer
brief, case study with recorded Q1–Q7 runs, demo script, README framing;
spec `docs/specs/2026-12-03-path1-simulated-customer-deployment.md`).
Next: Path 2 (public eval story) per the sequencing above, then Paths 5, 3,
4 and 6. No new milestone should be implemented without an explicit request.
