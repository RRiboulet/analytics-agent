# Q4 — payment types: order value, disputes, cancellations, scores

Brief quote: *"Do installment payments come with bigger orders? Do some
payment types come with more disputes, cancellations or bad scores?"*

**Entrypoint:** analyst CLI (`uv run python -m app.agent "<question>"`)
**Provider/env:** `LLM_PROVIDER=openrouter`, Olist database up, MCP server on
localhost:8000.

## Run 1 — installments vs order value: ANSWERED (after one poor answer)

First attempt — *"Do installment payments come with bigger orders? Compare
average order value between installment payments and other payment types."* —
**completed but answered poorly** (1 attempt): the agent treated
`payment_type = 'installment'` as a category. In this dataset installments are
a *count* (`payment_installments`) on credit-card payments, not a payment
type, so the answer reported nulls and concluded no comparison was possible.
The conclusion ("data does not support claims") is honest but the run did not
answer the question.

Retry that answered it:

```bash
uv run python -m app.agent "Compare average payment value for orders paid with many installments versus few installments, and list average payment value by payment type."
```

- Status: completed (1 attempt)
- SQL executed: `AVG(payment_value)` grouped by
  `payment_installments > 3` and `payment_type`.

Answer (verbatim):

> - Boleto: 145.03
> - Credit Card: 114.03
> - Debit Card: 142.57
> - Not Defined: 0.00
> - Voucher: 65.70
>
> The average payment value for orders paid with many installments (more than 3) is:
> - Credit Card: 247.02
>
> ...the average payment value for few installments is lower across all types listed.

So: yes — orders paid in more installments carry roughly double the value
(247.02 vs 114.03 on credit cards).

## Run 2 — cancellations by payment type: ANSWERED

```bash
uv run python -m app.agent "What share of orders were canceled for each payment type?"
```

- Status: completed (1 attempt)

Answer (verbatim):

> - Boleto: 0.48%
> - Credit Card: 0.58%
> - Debit Card: 0.46%
> - Not Defined: 100%
> - Voucher: 1.99%

Cancellations are low and broadly similar across real payment types; the
"not defined" type is 100% canceled (those are the null/abandoned payment
records, consistent with the null-year revenue row in Q1).

## Run 3 — review scores by payment type: FAILED AND RECORDED

Two attempts — *"Do orders paid with different payment types have different
cancellation rates or different average review scores? Compare order outcomes
by payment type."* and *"What is the average customer review score for orders
paid with each payment type?"* — both **failed after 5 attempts each**, with
the same recurring failure mode: the generated SQL aliased the
`order_reviews` table as `or`, a SQL reserved word
(`JOIN order_reviews or ...` → `syntax error at or near "or"`), and the retry
budget never recovered from it.

## Verdict: partially answered

Installments-vs-order-value and cancellations-by-payment-type are answered
with grounded numbers. Review scores by payment type could not be produced —
the analyst repeatedly generated invalid SQL (`or` as a table alias) and
failed; the failure is recorded here rather than papered over. Note: this
dataset has no dispute/refund records, so the "disputes" part of the brief
question has no data to answer from.
