# Recorded runs: customer brief answers

Every brief question (`docs/customer-brief.md`, Q1–Q7) was answered by genuine
CLI runs of the existing system (analyst: `python -m app.agent`; manager:
`python -m app.manager --out <dir>`), recorded here verbatim, including
failures. All commands were run from `/workspace/analytics-agent/`.

**Environment (names only, values never recorded):** `LLM_PROVIDER=openrouter`
with `OPENROUTER_API_KEY` / `OPENROUTER_MODEL` read from the environment;
MCP server (`uv run python -m app`) on localhost:8000; Olist PostgreSQL up at
`postgres:5432` (`DATABASE_URL`). Manager retries used
`MANAGER_MAX_ATTEMPTS=4`.

| # | Brief question (tag) | Artifact | Entrypoint | Verdict |
|---|---|---|---|---|
| (smoke) | Smoke test: "How many orders are in the database?" | `smoke/answer.md` | analyst CLI | answered (99,441 orders) |
| Q1 | "Where is the money?" (revenue-driving categories, and is it changing? | `q1-revenue/answer.md` | analyst CLI | answered (top category beleza_saude $1,258,681.34; revenue rising 2016→2018) |
| Q2 | Delivery getting slower? Do late deliveries show up in customer scores? | `q2-delivery-scores/answer.md` | manager CLI (×2) | failed-and-recorded: synthesis emitted ungrounded numbers twice; groundedness boundary withheld the report |
| Q3 | Seller shortlist: quiet decliners, late/cancel-prone sellers | `q3-sellers/answer.md` | manager CLI (×2) | failed-and-recorded: sub-analysis SQL hallucinated a column (run 1); ungrounded synthesis (run 2) |
| Q4 | Do installments come with bigger orders? Payment types vs disputes/cancellations/scores | `q4-payments/answer.md` | analyst CLI | partially answered: installments and cancellation share answered; review-score-by-payment-type failed (generated `order_reviews or` alias, 5 attempts); no dispute data in dataset |
| Q5 | Strong/weak states and regions; is it shipping costs? | `q5-regions/answer.md` | analyst CLI | answered: SP dominates ($5,202,955.05), RR weakest ($7,829.43); North/Northeast freight ~2.7× SP's $15.15 |
| Q6 | Slow months: seasonality or something broken? | `q6-seasonality/answer.md` | analyst CLI | partially answered: monthly counts grounded (Nov 2017 peak 7,544 orders); extract ends in partial months (Sep/Oct 2018), which the answer itself does not flag |
| Q7 | Open-ended anomaly hunt | `q7-anomalies/answer.md` | manager CLI (×2) | failed-and-recorded: same synthesis-layer groundedness failure twice; follow-up round did flag the data-cutoff months |

## Reproduction

Open the [DevContainer](../../../RUNNING.md#1-prepare-the-devcontainer).
PostgreSQL starts automatically. Start the MCP server in one terminal.

```bash
cd /workspace/analytics-agent
uv run python -m scripts.seed_metadata # if DB was recreated
uv run python -m app
```

In a second DevContainer terminal, check readiness before running a question.

```bash
cd /workspace/analytics-agent
curl --fail http://localhost:8000/ready

# analyst runs (each artifact's exact question is quoted in its answer.md):
LLM_PROVIDER=openrouter uv run python -m app.agent "<exact question from artifact>"

# manager runs (Q2/Q3/Q7; ~6–7 min each):
LLM_PROVIDER=openrouter uv run python -m app.manager --out /tmp/manager-run "<exact request from artifact>"
```

`LLM_PROVIDER`, `OPENROUTER_API_KEY`, `OPENROUTER_MODEL` and
`MANAGER_MAX_ATTEMPTS` come from the environment/`.env`; never commit values.

## Spot-check (independent read-only verification)

`psql` is not installed in this container, so the check ran through the
project venv's `asyncpg` against `$DATABASE_URL` with plain SELECTs (same
read-only spirit; no writes):

```sql
SELECT COUNT(*) FROM public.orders;
SELECT SUM(price) FROM public.order_items oi
  JOIN public.products p ON oi.product_id = p.product_id
  WHERE p.product_category_name = 'beleza_saude';
```

| Claim (source run) | Recorded | Independent | Match |
|---|---|---|---|
| Order count (`smoke/answer.md`) | 99,441 | 99,441 | ✅ |
| beleza_saude revenue (`q1-revenue/answer.md`) | $1,258,681.34 | 1,258,681.34 | ✅ |

## Honesty notes

- Q2/Q3/Q7 were each attempted twice through the manager path (default and
  `MANAGER_MAX_ATTEMPTS=4`); both failure modes (hallucinated SQL columns at
  the analyst layer; ungrounded synthesis numbers caught by the groundedness
  boundary) are recorded with the verbatim errors in each artifact. Per the
  original run conditions, no code was modified to work around the failures.
- Failed analyst attempts (hallucinated `unit_price`/`quantity`,
  `purchase_timestamp`, `customers.zip_code`; invalid `UNION … ORDER BY`;
  the recurring `order_reviews or` reserved-word alias) are listed inside
  each question's artifact.
- Poor-but-completed answers are recorded as poor (Q4 run 1: the agent
  treated `payment_type='installment'` as a category).
