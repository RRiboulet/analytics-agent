# Analytics Agent

This repository ships an analytics deployment for a customer: Tucano Comércio
S.A., a fictional Brazilian marketplace operator (the engagement is simulated,
the system and the measurements behind it are real, see
[`docs/fde-portfolio-roadmap.md`](docs/fde-portfolio-roadmap.md) for the
portfolio framing). Their Head of Marketplace Operations sent a deliberately
vague, messy analytics memo, the
[customer brief](docs/customer-brief.md): no table names, no schema hints, no
agreed definitions. What answered it is the shipped, evaluated system below:
brief, manager/analyst runs, grounded reports, with the committed evidence in
the [case study](docs/case-study.md) and
[`docs/case-study/runs/`](docs/case-study/runs/) (the Q1–Q7 answers, failures
included), and a 5-minute [demo script](docs/demo-script.md) that walks the
same path with the exact commands.

Underneath the deployment, it is an autonomous analytics system over a
realistic relational dataset (Olist Brazilian e-commerce), built as a local
demonstration:

- a **read-only MCP server** exposing database capabilities (table discovery, schema inspection, bounded `SELECT` queries, semantic metadata search) over PostgreSQL 16
- a **SQL safety layer** enforcing strictly read-only access — the agent can never gain unrestricted database access
- an **analytics agent** that answers natural-language analytical questions end-to-end: retrieve metadata → generate SQL → validate → execute through MCP → analyze → answer, with bounded retry recovery and optional Langfuse tracing
- an **autonomous manager** that decomposes a management request into up to four parallel analyst runs, inspects the evidence, and reports only what the database supports
- a **loopback web surface** that streams a run's pipeline live and ends with that report
- **evaluation tooling** (deterministic reference-SQL benchmark) and observability for the full workflow

## Olist evaluation · 15 December 2026

Both suites used DeepSeek V4.1 Flash 1214 through OpenRouter.

| Benchmark | Result | Mean time per case | MCP calls |
|---|---|---:|---:|
| [Analyst](docs/evaluation/2026-12-15/analyst.md) | 24/30 reference results matched (80.0%) | 4.761 s | 120 |
| [Manager](docs/evaluation/2026-12-15/manager.md) | 6/6 structural passes (100.0%) | 90.248 s | 146 |

The analyst missed six references, including two cases where the output
columns differed. The manager checks cover completion, question budgets,
evidence and grounding. They cannot establish business correctness.
MCP counts measure tool usage. Both reports include reproduction commands.

[Application CI](.github/workflows/application.yml) runs Ruff and pytest
on pushes and pull requests. Live model evaluations run separately.

## Repository layout

| Path | Purpose |
|---|---|
| `analytics-agent/` | The project home: MCP server, analytics agent, DB init scripts, tests |
| `PLAN.md` | Project plan, milestones, architectural decisions |
| `AGENTS.md` | Instructions for coding agents working in this repo |
| `.pi/` | The pi package declaration (`.pi/settings.json`) |
| `.devcontainer/` | VSCode Dev Container definition |

## Documentation

- [Run the analyst, manager and benchmarks](RUNNING.md)
- Project setup, running the server and the web surface, and connecting a client: [`analytics-agent/README.md`](analytics-agent/README.md)
- Development workflow, conventions, and safety rules: [`AGENTS.md`](AGENTS.md)
- Roadmap and milestones: [`PLAN.md`](PLAN.md)
- Customer brief (the fictional customer's memo): [`docs/customer-brief.md`](docs/customer-brief.md)
- Case study (brief, shipped system, measured results, recorded runs): [`docs/case-study.md`](docs/case-study.md) and [`docs/case-study/runs/`](docs/case-study/runs/)
- 5-minute demo script: [`docs/demo-script.md`](docs/demo-script.md)
- FDE portfolio roadmap: [`docs/fde-portfolio-roadmap.md`](docs/fde-portfolio-roadmap.md)

## Development environment

The project is developed inside a VSCode Dev Container providing Python 3.13, `uv`, Node.js, Codex, Pi, tmux, and PostgreSQL as a service of the devcontainer's own compose stack (`postgres:5432`, data on the explicitly named `analytics-postgres` volume). There is no Docker daemon inside the container. Open the repo in VSCode and select **Dev Containers: Reopen in Container...**, or on a headless host use `devc analytics-agent` from `my-agent-setup`.

## Codex

Run `codex` inside the container. For a first sign-in on a headless host,
run `codex login --device-auth` inside the container. The private
`codex-config` volume keeps settings and sessions across rebuilds.

The image installs general skills from `.devcontainer/codex-skills/` into
`/etc/codex/skills/`. Rebuild to refresh these or the pinned CLI. The three
analytics skills in `.agents/skills/` load directly from the checkout.
See [AGENTS.md](AGENTS.md) for the planning and implementation commands.

## Pi agent extensions

The pi extensions and skills come from [RRiboulet/my-agent-setup](https://github.com/RRiboulet/my-agent-setup), not from a vendored copy. The image clones the tag recorded in `.devcontainer/my-agent-setup.version` to `/opt/pi-packages/my-agent-setup`, outside the persistent agent dir, and `postCreate.sh` points the container's own settings at that path. The pin is recorded once in `.devcontainer/my-agent-setup.version` and names a released tag, so a bump is a conscious step; its CI check and `postCreate` both fail if the recorded pin, the Dockerfile and the running image drift apart.

The review-triage policy comes from `.devcontainer/pi/review-triage.json` and is seeded into the container's agent dir only when that dir has no `review-triage.json` yet, so a fresh volume or another host gets the same judge and reviewers while an edit made inside a running container survives a rebuild.

The container does not share a pi volume or credentials with any other project. Provider keys and `GH_TOKEN` arrive from the host environment (`devc` sources `~/.config/devc/env`), and sessions, trust and gh config stay on this project's private `pi-config` volume.

The package's `subagent` extension lets the main agent delegate isolated tasks to child pi processes that run in detached `tmux` sessions:

- `subagent` starts a child and returns immediately, so the main agent is **not blocked** and can launch more subagents or keep working. Runs execute concurrently (bounded by `PI_SUBAGENT_MAX_CONCURRENT`, default `4`).
- `subagent_status` inspects runs and their output; `subagent_wait` blocks for selected runs; `subagent_cancel` stops one; `subagent_clean` reaps finished tmux sessions/run dirs. While a run is live, `subagent_status` also reports the child's **activity phase** (`starting`/`active`/`waiting`/`done`) with its current scope and tool, read from a throttled snapshot the child writes next to its result file.
- Each run reports tokens/turns/cost parsed from the child session. `/subagents` opens a live dashboard with pane/output preview, cancel, and attach commands.
- Children default to the **OpenRouter** provider (inheriting the parent model), trust the project only when the parent does, and persist state under `~/.pi/agent/tmux-subagents/<session-id>/`. Finished tmux sessions auto-reap (`PI_SUBAGENT_AUTO_REAP`, default `true`); old run dirs are GC'd after `PI_SUBAGENT_GC_DAYS` (default `7`).
- Attach to a running child interactively with the printed `pi --attach-subagent <id>` command.

Relevant environment variables: `PI_SUBAGENT_MAX_CONCURRENT`, `PI_SUBAGENT_NOTIFY` (default `true`), `PI_SUBAGENT_KILL_ON_SHUTDOWN` (default `false`), `PI_SUBAGENT_AUTO_REAP` (default `true`), `PI_SUBAGENT_REAP_DELAY_MS`, `PI_SUBAGENT_GC_DAYS` (default `7`), `PI_SUBAGENT_PROVIDER`, `PI_SUBAGENT_MODEL`.

Besides `subagent`, the package provides the `answer`, `continue`, `goal`, `review`, `session-breakdown`, `repo-explorer` and `opencode-go-provider` extensions, and the shared `commit`, `github`, `librarian`, `native-web-search`, `tmux` and `update-changelog` skills.

The package keeps its own Node test suite (see `.pi/extensions/subagent/test/` in [RRiboulet/my-agent-setup](https://github.com/RRiboulet/my-agent-setup)); this repo's gate is the Python suite (`ruff format`, `ruff check`, `uv run pytest`).
