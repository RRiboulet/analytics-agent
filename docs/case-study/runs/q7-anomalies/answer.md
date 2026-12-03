# Q7: open-ended anomaly hunt

Brief quote: *"Is anything weird going on that we haven't thought to ask
about? Big orders that look odd, categories or sellers that exploded out of
nowhere, revenue that doesn't behave like the rest."*

**Entrypoint:** manager CLI (`uv run python -m app.manager --out …`): it is the
most open-ended brief question, needs decomposition and synthesis.
**Provider/env:** `LLM_PROVIDER=openrouter`, Olist database up, MCP server on
localhost:8000. `MANAGER_MAX_ATTEMPTS=4` on the retry.

## Result: FAILED AND RECORDED (2 runs, both attempts)

Both runs decomposed the hunt sensibly (e.g. *"top 10 largest orders by total
value vs the average"*, *"categories with the highest percentage increase in
sales volume quarter over quarter"*, *"sellers with a sudden spike in
orders"*, *"days/weeks with revenue deviating significantly from the daily
average"*) and executed 11–12 read-only queries (28–34 MCP calls), but the
synthesis stage repeatedly cited numbers absent from the evidence result sets
and the groundedness checker refused the report both times:

> `Error: Report number 10.0 does not appear in any evidence result set or
> task context (groundedness violation).` (run 1)
>
> `Error: Report number 5.0 does not appear in any evidence result set or
> task context (groundedness violation).` (run 2)

The follow-up round is revealing: the manager's own follow-up questions were
*"What are the reasons for the absence of recorded revenues in the last
year?"* and *"Can we investigate if there are any issues with the data
collection or reporting processes that might explain the lack of revenue
data?"*, i.e. it noticed the extract's data-cutoff months (Sep/Oct 2018,
Dec 2016) from the evidence.

CLI logs: `attempt1-cli.txt` (run 1); run 2 output recorded in this file.

## Verdict: failed-and-recorded

The system could not deliver the anomaly report end-to-end in this
environment: same synthesis-layer groundedness failure as Q2/Q3, twice. The
groundedness boundary correctly withheld an ungrounded report. Notably, the
analyst runs for Q1/Q6 independently surfaced the two most eyebrow-raising
data facts (Nov 2017 peak of 7,544 orders, and near-zero Sep/Oct 2018 counts
from the extract cutoff), which a real FDE would hand over with the caveat.
