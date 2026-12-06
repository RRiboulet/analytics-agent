# 5-minute demo script

A minute-by-minute script for presenting the Tucano Comércio deployment live.
Companion artifacts: [`docs/case-study.md`](case-study.md) (the write-up) and
[`docs/case-study/runs/README.md`](case-study/runs/README.md) (the recorded
evidence).

**Live vs recorded.** Analyst CLI runs finish in seconds and are shown live.
Manager runs take ~6 minutes per scenario (measured mean 355.7–398 s), far
too long for the slot, so manager behavior is shown from committed artifacts.
All commands run from `analytics-agent/`; provider config comes from the
environment (`LLM_PROVIDER`, `OPENROUTER_API_KEY`, `OPENROUTER_MODEL`,
`DATABASE_URL`); values are never shown on screen.

---

## 0:00–0:30: The setup (live)

Say: *"This is a customer deployment: a PostgreSQL database, and an analytics
agent that reaches it only through a read-only MCP boundary."*

```bash
cd /workspace/analytics-agent
docker compose up -d postgres      # customer DB (Olist data)
uv run python -m app               # terminal 1: MCP server on localhost:8000
```

What the audience sees: the MCP server come up against the customer's
database. Point out that the agent has no database credentials; its only
access is the MCP `query` tool behind a SELECT-only safety layer.

## 0:30–1:30: The vague brief (live, read aloud)

Open [`docs/customer-brief.md`](customer-brief.md) and read two questions in
Renata's own words, e.g.:

> "We have numbers everywhere, but nobody can answer the questions the board
> is actually asking."

> "Which product categories actually drive our revenue, and is that changing?
> Caio thinks a couple of the 'exciting' categories are small potatoes and the
> boring ones pay the bills. Prove him right or wrong."

Say: *"No table names, no schema hints, no definitions. This is what FDEs
actually receive."*

## 1:30–3:30: Run the system on a question that works (live)

Use the smoke question through the analyst CLI:

```bash
uv run python -m app.agent "How many orders are in the database?"
```

Expected output: the agent discovers the schema, emits validated SQL through
the MCP boundary, and answers **"There are 99,441 orders in the database."**
in a few seconds (recorded in `docs/case-study/runs/smoke/answer.md`).

Then, if time allows, one business question:

```bash
uv run python -m app.agent "Which customer states generate the most revenue and which generate the least? Show total item revenue per customer state."
```

Expected: **SP $5,202,955.05 / RR $7,829.43** (recorded in
`docs/case-study/runs/q5-regions/answer.md`).

**About the manager:** the multi-part manager runs (~6 minutes each) are shown
as *pre-recorded artifacts*, not live. Those artifacts are genuine runs of the
existing system, reproducible with the exact manager command from
[`docs/case-study/runs/README.md`](case-study/runs/README.md) (Reproduction
block), run per artifact with the request quoted in its `answer.md`:

```bash
LLM_PROVIDER=openrouter uv run python -m app.manager --out /tmp/manager-run "<exact request from artifact>"
```

Have `docs/case-study/runs/README.md` open to show that all seven brief
questions were recorded this way, answered or not.

## 3:30–4:30: The groundedness story (pre-recorded artifacts)

Show the two sides side by side:

- **A rejected report:** open
  [`docs/case-study/runs/q2-delivery-scores/answer.md`](case-study/runs/q2-delivery-scores/answer.md).
  The manager executed 10–11 read-only queries (28–34 MCP calls) and produced
  plausible sub-analyses, but the synthesis emitted numbers not present in
  any evidence result set, and the deterministic groundedness gate withheld
  the report: *"Report number 4.16 does not appear in any evidence result set
  or task context (groundedness violation)."*
- **An accepted report:** any answered artifact, e.g.
  [`docs/case-study/runs/q1-revenue/answer.md`](case-study/runs/q1-revenue/answer.md);
  every figure in it traces to an executed query.

Say the one sentence on the boundary: *"And at no point can any of this write
to the customer's database: every query passes a SELECT-only safety layer."*

## 4:30–5:00: Close

- Where the full story lives: [`docs/case-study.md`](case-study.md).
- What the eval numbers say (PLAN.md M8 records, measured 2026-11-16/17):
  analyst benchmark **23/30**, manager benchmark **6/6 scenarios**, ~10–11 s
  per analyst case, ~6 minutes per manager scenario, 4.0 MCP calls per
  analyst run with 0 unattributed calls.
- The claim, verbatim: **the system never ships a fabricated answer: when
  the model produces numbers it cannot trace to executed queries, the report
  is withheld, and that refusal is recorded like any other result.**
- Independent spot-checks matched: 99,441 orders and the beleza_saude revenue
  $1,258,681.34 both re-verified with plain read-only SQL.
