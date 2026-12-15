---
name: sql-safety
description: "Verify analytics-agent read-only SQL validation, MCP query handling, result limits and PostgreSQL role permissions."
---

Inside the devcontainer, run the focused checks from the assigned checkout.

```bash
cd "$(git rev-parse --show-toplevel)/analytics-agent"
uv run --frozen pytest -q tests/test_sql_safety.py tests/test_tools.py tests/test_olist_database.py::test_readonly_role_grants_select_only
```

Follow `validate_and_bound_query` in `app/sql_safety.py` through `app/tools/query.py` to `PostgresClient.query` in `app/data_sources/postgres.py`. Check ordinary SELECT and read-only CTE behavior, rejection before DB access, empty entries on failure, timeout and returned row count. Distinguish limits applied before execution from client-side slicing. Check that infrastructure errors stay masked.

Compare `db/init/03_readonly_role.sql` and `04_metadata.sql` with the effective application role. For a live check use the configured application connection in a read-only transaction. Check `current_user`, expected SELECT grants and individual write privileges via `has_table_privilege` on public tables. Report unexpected grants and missing coverage. Never substitute the admin connection.

The existing `test_readonly_cannot_write` issues a real DELETE. Use it only on a disposable test database. Keep negative execution tests on a fake client otherwise. Report validator, MCP and live privilege evidence separately.
