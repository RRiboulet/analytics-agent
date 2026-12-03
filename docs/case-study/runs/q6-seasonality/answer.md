# Q6 — slow months, seasonality, and "is something broken?"

Brief quote: *"Did something happen to our sales recently? … When are our
strong and weak periods, and how do the last few months compare to the same
months before?"*

**Entrypoint:** analyst CLI (`uv run python -m app.agent "<question>"`)
**Provider/env:** `LLM_PROVIDER=openrouter`, Olist database up, MCP server on
localhost:8000.

## Run 1 — monthly order counts: ANSWERED

```bash
uv run python -m app.agent "How many orders were placed in each month? Group orders by month of order_purchase_timestamp and count them per month."
```

- Status: completed (1 attempt)
- SQL executed: `DATE_TRUNC('month', order_purchase_timestamp)`, `COUNT(order_id)`
  grouped by month.

Answer (verbatim, selected months):

> - November 2017: 7544 orders
> - January 2018: 7269 orders
> - March 2018: 7211 orders
> - February 2018: 6728 orders
> - December 2017: 5673 orders
> - September 2017: 4285 orders
> - November 2018: (data ends — see note)
> - September 2018: 16 orders
> - October 2018: 4 orders
> - December 2016: 1 order
> - September 2016: 4 orders

Key patterns: November is the strongest month in both full years (Nov 2017 is
the all-time peak at 7,544 orders — Black Friday season); the trailing
September/October 2018 counts (16 and 4) and the near-empty Dec 2016 / Sep
2016 months are **data-cutoff artifacts of the extract**, not business
collapse — the answer itself presents them as counts without flagging this,
so the seasonality conclusion must be read with that caveat.

## Failed attempts (recorded honestly)

*"How many orders were placed in each month across our history? Show monthly
order counts."* and a rephrasing — both **failed after 5 attempts each**: the
agent repeatedly hallucinated a `purchase_timestamp` column on `orders`
instead of `order_purchase_timestamp`, and two rephrasings did not fix it; the
third phrasing (naming the column) succeeded on the first attempt.

## Verdict: partially answered

Strong and weak periods are answered with grounded monthly counts (November
peaks, early-2016 months are sparse in the data). The "last few months vs same
months before" comparison is **not reliably answerable from this dataset**
because the extract ends in a partial month; the run surfaces the raw counts
but does not itself distinguish data cutoff from business decline — a board
member would need that caveat stated, which the recorded run does not add.
