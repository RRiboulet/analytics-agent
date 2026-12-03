# Smoke test — provider & database liveness

Run before recording the brief answers, to verify a live LLM provider and a
reachable database:

```bash
uv run python -m app.agent "How many orders are in the database?"
```

- Status: completed (1 attempt)
- SQL executed: `SELECT COUNT(order_id) FROM orders LIMIT 100`

Answer (verbatim):

> There are 99,441 orders in the database.

Environment: `LLM_PROVIDER=openrouter` (hosted provider; API key read from the
environment, value never recorded here), MCP server on localhost:8000, Olist
PostgreSQL up (TCP `postgres:5432` reachable).
