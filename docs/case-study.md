# Case study — Tucano Comércio S.A.

> **Note: the customer is fictional.** Tucano Comércio S.A. is a simulated
> customer written for this engagement ([`docs/customer-brief.md`](customer-brief.md));
> the data behind it is the public Olist Brazilian e-commerce dataset. The
> system, the runs and the measurements are real.

This is the story of a deployment: a vague memo from a customer who has
numbers everywhere and no answers, a shipped system, and what happened when
it was pointed at their questions.

---

## 1. The brief

On 12 March 2019, Renata Vasques — Head of Marketplace Operations at Tucano
Comércio S.A., a Brazilian marketplace that takes a cut on every transaction
and runs the logistics leg for most of its sellers — sent her analytics team a
memo that starts with an apology for the chaos. A reorg has split one analytics
job three ways, the board meeting is coming, and reporting has not kept up
with growth. Her summary of the situation is the brief in one line: *"We have
numbers everywhere, but nobody can answer the questions the board is actually
asking."*

The memo contains seven questions, roughly as they were asked, with no table
names, no schema hints and no definition of "revenue", "late" or "quiet
decliner". Where is the money coming from, and is it changing? Are deliveries
getting slower, and do late deliveries actually show up in customer scores?
Which sellers are quietly sliding? Do installments come with bigger orders?
Which states are we weak in, and is it shipping costs? Is the recent slowdown
seasonality or something broken? And finally: *is anything weird going on that
we haven't thought to ask about?*

Three stakeholders need different slices of the same answer set: Renata wants
a short list of things to act on, Caio (Category Manager) wants proof about
which categories carry the business, and Bianca (Customer Experience Lead)
wants evidence she can take to the logistics vendor meeting — not vibes. The
full memo is at [`docs/customer-brief.md`](customer-brief.md).

## 2. The system

What was deployed against that memo is the existing analytics pipeline,
unchanged, pointed at the customer's PostgreSQL database:

- **Read-only MCP capability boundary.** The agent never touches the database
  directly: all access goes through an MCP server whose `query` tool sits
  behind a SELECT-only SQL safety layer (no `INSERT`, `UPDATE`, `DELETE`,
  `DROP`, `ALTER`, `TRUNCATE` — enforced and tested). The agent can answer
  questions about the customer's database; it can never mutate it.
- **Semantic schema discovery.** Table and column metadata lives in
  PostgreSQL with `pgvector` embeddings, so the analyst discovers the schema
  by meaning ("payments", "delivery", "reviews") rather than by being handed
  a schema.
- **Iterative analyst agent.** A LangGraph agent runs a
  discover → generate SQL → validate → execute → answer loop, retrying when
  SQL fails, and only answers from executed query results.
- **Manager with a groundedness gate.** For multi-part questions, a manager
  decomposes the request into bounded parallel sub-analyses, then composes a
  report grounded only in recorded evidence. The groundedness check is a
  deterministic component outside the LLM path: it verifies every number in a
  draft report appears in an evidence result set, and refuses to ship the
  report when it doesn't.
- **Fail-open observability.** Traces (questions, SQL, results) export to
  Langfuse; when the sink is unreachable the run continues.

## 3. What the runs showed

Every brief question was put to the system in real CLI runs on a live hosted
provider, with the results recorded verbatim — including the failures — under
[`docs/case-study/runs/`](case-study/runs/README.md). A smoke run confirmed
the pipeline end to end: *"How many orders are in the database?"* → **99,441
orders**, later re-verified independently through a separate read-only
connection (see below).

**Answered on demand.** Q1 ("Where is the money?") came back in two analyst
runs: the top revenue category is `beleza_saude` at **$1,258,681.34**
(`q1-revenue/answer.md`), with yearly revenue rising **$49,785.92 (2016) →
$6,145,900.29 (2017) → $7,394,287.06 (2018)**. Q5 (regional performance) got
the same treatment: São Paulo dominates at **$5,202,955.05** while Roraima is
the weakest state at **$7,829.43**, and the weak North/Northeast states are
exactly the expensive-to-ship ones — average freight **$42.98 (RR) vs $15.15
(SP)**, roughly 2.7× (`q5-regions/answer.md`). For Renata, that resolves both
rumors in her memo: the North/Northeast is weak *and* it is a shipping-cost
story.

**Partially answered.** Q4 (payments) was half-answered: the installment and
cancellation questions completed, but the review-score-by-payment-type query
failed after 5 attempts on a repeated SQL error, and the dataset simply has no
dispute data — recorded as such (`q4-payments/answer.md`). Q6 (seasonality)
grounded the monthly order counts (November 2017 peak: **7,544 orders**) but
the answer does not flag that the extract's final months are partial — a real
limitation, recorded in the artifact (`q6-seasonality/answer.md`).

**Refused to answer.** Q2 (delivery speed vs review scores), Q3 (seller
shortlist) and Q7 (open-ended anomaly hunt) were each attempted twice through
the manager path, and each time the deterministic groundedness gate withheld
the synthesis report because the model emitted numbers not traceable to any
recorded evidence — e.g. *"Report number 4.16 does not appear in any evidence
result set or task context (groundedness violation)"* (`q2-delivery-scores/`,
`q3-sellers/`, `q7-anomalies/`). We present these as the system working as
designed: an honest "no answer" is safer than a plausible-looking fabricated
one, and a real FDE would fall back to the analyst CLI, which answered similar
focused questions for Q4/Q5. No code was modified to work around the failures.

**Independent spot-checks.** Two headline numbers were re-verified through a
separate read-only SQL connection (plain SELECTs, no agent involved): the
order count (99,441) and the `beleza_saude` revenue ($1,258,681.34) both
matched the recorded answers exactly.

## 4. Measured properties

All benchmark figures below are from the PLAN.md M8 measurement records
(measured 2026-11-16/17 on `opencode`/`deepseek-v4.1-flash`); the run figures
are from the ticket-02 artifacts above. Nothing here is projected.

- Analyst benchmark: **23/30** after the token-cap fix (**24/30** at the
  original caps; the old 512-token answer cap had caused 2 truncation
  failures), 0 retries, all failures genuine result-set mismatches.
- Manager benchmark: **6/6 scenarios**.
- Latency: ~**10–11 s** per analyst benchmark case; manager scenarios averaged
  **355.7–398 s** (mean 355.7 s with parallel sub-analyses vs 366.9 s serial
  baseline; 398 s in the later validation) — minutes per question, by design.
- Database usage: **4.0 MCP calls per analyst run** (145 calls over 36 analyst
  runs), all attributed per run — 0 unattributed calls.
- Parallel fan-out is real but bounded: four sub-analyses started within
  0.1 s (15/33/67/86 s) and the sub-analysis stage cost ~86 s instead of
  ~201 s serial (~2.3×), while end-to-end gain was modest (~3%) because the
  wave is bounded by its slowest member and synthesis stays serial.
- Spot-checks (ticket 02): both independent SQL verifications matched —
  99,441 orders and $1,258,681.34.

## 5. Limits and trade-offs, stated plainly

- **Result-set mismatches are the dominant failure mode.** The analyst's
  remaining benchmark failures are all cases where the model misreads what a
  query returned. This is the boundary that caused every Q2/Q3/Q7 manager
  failure in the recorded session.
- **Latency is minutes for manager runs** (355.7–398 s per scenario). Fine
  for an overnight analyst workload, wrong for interactive use; the analyst
  path (~10–11 s per case) is the interactive surface.
- **Observability exports to SaaS.** Trace payloads — questions, generated
  SQL, query results — go to Langfuse Cloud. The same tracer points at a
  self-hosted instance by changing `LANGFUSE_HOST`; no code change. A
  hosted provider (`openrouter`) adds an analogous third-party exposure.
- **The data ends mid-2018.** The extract's last months are partial
  (September/October 2018), which affected Q6's tail and which the recorded
  answer did not flag; the follow-up round in `q7-anomalies/` did catch it.
- **The manager synthesis layer failed this provider's grounding checks in
  the recorded session** — twice per question, across Q2/Q3/Q7. Retrying with
  a different provider or model, or improving synthesis grounding, is future
  work; we claim the gate held, not that the synthesis layer is fixed.
