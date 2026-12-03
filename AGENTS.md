# Project Instructions

## Development Environment

This project is developed inside a **VSCode DevContainer** purpose-built for the **pi and Mistral Vibe coding agents**.

Do **not** perform development work on the local host. All development commands, tests, dependency management, database operations, and application execution must happen inside the DevContainer.

To open the environment:

1. Open the project folder in VSCode.
2. Select **Dev Containers: Reopen in Container...**.
3. The container image is defined in `.devcontainer/Dockerfile`.
4. Container orchestration is defined by `.devcontainer/devcontainer.json` and the project's Docker Compose configuration.

The container provides:

* Python 3.13
* `uv` for Python dependency management
* Node.js LTS
* the `pi` coding agent
* the Mistral Vibe CLI (`vibe`)
* git
* ruff
* pytest

There is **no Docker daemon inside the container**. PostgreSQL runs as a service
of `.devcontainer/docker-compose.yml` (image `pgvector/pgvector:pg16`, data on the
explicitly named `analytics-postgres` volume), so `devcontainer up` starts it and
the app reaches it at `postgres:5432` — `containerEnv` sets `DATABASE_URL` and
`ADMIN_DATABASE_URL` to that host, overriding the `localhost` values in `.env`,
which remain correct for a host run. On container startup the project environment
is prepared and the server waits for PostgreSQL's TCP listener.

The pi extensions and skills are not vendored here. The image bakes
[RRiboulet/my-agent-setup](https://github.com/RRiboulet/my-agent-setup) at the
release recorded in `.devcontainer/my-agent-setup.resolved` under
`/opt/pi-packages/my-agent-setup`, and `postCreate.sh` declares that baked path in
the container's own agent settings. No other container shares this project's
private state — its `pi-config` volume or its Vibe state — with this one. The
deliberate exception is pi's auth and model-catalog state, shared host-wide
through `~/.pi/shared-agent-state` (below); Vibe holds no credentials at all,
only environment-provided keys.

The agent versions are resolved at build time and recorded, not pinned in the
Dockerfile: devcontainer.json's `initializeCommand`
(`.devcontainer/resolve-agent-versions.sh`, the vendored agent kit) reads the
`.devcontainer/<subject>.version` files before the build and writes the ignored
`.devcontainer/<subject>.resolved` records the Dockerfile copies and installs —
`pi-cli` from npm, `mistral-vibe` from PyPI, and `my-agent-setup` from the newest
stable release tag. The policy is `latest`, so a normal rebuild picks up a new
release without `--no-cache`; `postCreate.sh` verifies the baked package's tag
against the record. To pin an exact release instead, put it in the `.version`
file and rebuild. `sh .devcontainer/check-agent-versions.sh` is the offline gate
that the version files, Dockerfile and `postCreate.sh` agree.

Mistral Vibe runs beside pi the same way. Its CLI installs from the recorded
PyPI resolution, and its state — config, sessions, trust — is private to this
project on the `analytics-agent-vibe-config` volume mounted at `~/.vibe`
(`VIBE_HOME`). The kit stays on the latest my-agent-setup release, which no longer ships a
Vibe-specific plugin or `--vibe` install mode (retired upstream in v3.x);
one release still serves pi and Vibe: `postCreate.sh` seeds that volume
idempotently from `$PI_PACKAGE` (`/opt/pi-packages/my-agent-setup`), the
same baked copy the release-clone layer already verified - via the
installer's `--user`/`--instructions` surface, plus the `vibe-plugin/`
plugin linked at seed time only when a release ships one. Vibe never stores credentials: `MISTRAL_API_KEY`
arrives from the host environment through `containerEnv`, like the pi
providers' keys.

Credentials and model catalogs are shared, sessions are not. Before the build,
devcontainer.json's `initializeCommand` first runs
`.devcontainer/setup-shared-pi-state.sh`, which makes `~/.pi/shared-agent-state`
on the host the single source of truth for `auth.json`, `models-store.json` and
`models.json` (seeding the catalog from `.devcontainer/pi/models.json` only
where the host had no independent claim); compose bind-mounts that directory at
`/shared-pi-state`, and `postCreate.sh` links the container's agent dir to it
(`.devcontainer/link-shared-pi-state.sh`, backing up any private copy). The
shared-state scripts require a Linux host with GNU coreutils (`mv -T`,
`readlink -f`, `cmp`). pi
sessions, settings, trust and the review-triage policy stay private to this
project's `pi-config` volume.

## Working Directory

Coordination and planning docs (`AGENTS.md`, `PLAN.md`) live at the repo root `/workspace`.

The project code lives in `analytics-agent/` — the **permanent project home**.

Run `uv`, `uvx`, pytest and ruff from `analytics-agent/`. Relative paths such as `app/`, `db/`, and `tests/` in this file and in `PLAN.md` are relative to that directory.

## Project Context

Before making architectural or substantial implementation changes:

1. Read `PLAN.md`.
2. Inspect the existing repository and relevant implementation.
3. Understand what already works.
4. Prefer extending existing functionality over rewriting it.
5. Identify the smallest coherent change that satisfies the current milestone.

`PLAN.md` is the source of truth for the current project direction, milestones, architectural decisions, and project status.

If implementation reveals that a decision in `PLAN.md` is incorrect, unsafe, unnecessarily complex, or incompatible with the existing system, do not silently work around it. Explain the issue and propose an update before making a consequential architectural change.

Do not implement future milestones unless explicitly requested.

## Subagents

Subagents are non-blocking. `subagent` returns immediately; the main session stays interactive while children run in their own tmux sessions.

* Start every independent task at once, then keep working. Do not serialize tasks that could have run in parallel.
* Inspect progress with `subagent_status`, which is also non-blocking.
* **Do not call `subagent_wait` unless the user explicitly asks you to wait.** It blocks the main agent until runs finish, which defeats the point of delegating. Reading a result early is not a reason to wait; collect it when you actually need it.
* Concurrency is capped by `PI_SUBAGENT_MAX_CONCURRENT` (default 4). Runs beyond the cap are queued and start automatically as slots free up, so a "queued" result is not a failure.

## Development Philosophy

The project is being developed incrementally.

Do not attempt to implement the entire V2 architecture in one step.

For substantial tasks:

1. Inspect.
2. Explain your understanding.
3. Propose an implementation approach.
4. Implement the defined scope.
5. Run relevant tests.
6. Run formatting and linting.
7. Report what changed and any remaining issues.

When requirements are ambiguous, identify the ambiguity and propose options rather than making a large speculative change.

Ask the user before proceeding when ambiguity affects:

* architecture
* security
* data integrity
* public interfaces
* significant scope
* irreversible decisions

For ordinary implementation details with a reasonable conventional solution, make the simplest reasonable choice, state the assumption briefly, and proceed.

## Existing Architecture

The current project contains:

* a Python MCP server
* PostgreSQL running as a compose service (`postgres:5432`)
* MCP tools for database interaction
* a SQL safety layer enforcing read-only access
* tests covering the existing MCP functionality
* database initialization scripts under `db/init/`

The existing functionality is valuable and should be preserved unless there is a clear reason to change it.

## Database Safety

The database is accessed through the MCP server.

The existing SQL safety boundary is a critical security property.

The analytics agent must never gain unrestricted database access.

Only read-only SQL is allowed for the analytics workflow.

Do not weaken, bypass, or remove the existing SQL validation boundary.

Any changes to SQL execution or safety must include appropriate tests.

## MCP

MCP is the capability boundary between the agent and PostgreSQL.

Existing MCP capabilities include:

* `list_tables`
* `describe_table`
* `query`

Future MCP capabilities should be added only when they provide a clear benefit to the analytics workflow.

MCP tools should remain focused on database capabilities rather than embedding agent-specific business logic.

## Python Environment

Use `uv` for dependency management:

```bash
uv add <package>
uv sync
uv run <command>
```

Python version: 3.13.

The virtual environment is located at `.venv/`.

## Secrets and Environment Files

- Never read, open, print, search, or otherwise inspect secret-bearing files,
  including `.env`, `.env.*`, `*.key`, `*.pem`, credential stores, and similar.
  These files (e.g. `.env`) contain live credentials and must remain private.
- Reference only `.env.example` (or other checked-in templates) to learn the names
  or shape of environment variables; never their values.
- Never include secret values in responses, logs, commits, code, tool output, or
  generated artifacts. If a command unexpectedly prints secrets, do not repeat or
  summarize them; report only that secrets were exposed and recommend rotation.
- Do not guess, reconstruct, or infer credential values. If a task needs a value
  not available through the environment/configuration, ask the user.
- Environment variables are already loaded into the process by the host/runtime;
  read them through the application's settings, not via the files that define them.

## Code Quality

Format:

```bash
ruff format .
```

Lint:

```bash
ruff check .
```

Run tests with:

```bash
uv run pytest
```

Run relevant tests during development and the full test suite before considering a milestone complete.

## Git

Use git for version control.

Prefer small, focused commits when commits are requested.

Do not modify or remove unrelated code merely to satisfy formatting or architectural preferences.

## Documentation

Keep `PLAN.md` up to date when a milestone, architectural decision, or significant implementation detail changes.

Do not turn `PLAN.md` into a detailed implementation log.

Keep architectural decisions concise and explain the reason behind important decisions.

## Communication

Keep responses concise and focused.

For implementation tasks, report:

* what was changed
* why it was changed
* tests/checks performed
* any remaining concerns

When beginning a new milestone, first verify the current repository state against `PLAN.md`.
