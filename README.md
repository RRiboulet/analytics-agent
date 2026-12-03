# Analytics Agent

An autonomous analytics system over a realistic relational dataset (Olist Brazilian e-commerce), built as a local demonstration:

- a **read-only MCP server** exposing database capabilities (table discovery, schema inspection, bounded `SELECT` queries, semantic metadata search) over PostgreSQL 16
- a **SQL safety layer** enforcing strictly read-only access — the agent can never gain unrestricted database access
- an **analytics agent** that answers natural-language analytical questions end-to-end: retrieve metadata → generate SQL → validate → execute through MCP → analyze → answer, with bounded retry recovery and optional Langfuse tracing
- an **autonomous manager** that decomposes a management request into up to four parallel analyst runs, inspects the evidence, and reports only what the database supports
- a **loopback web surface** that streams a run's pipeline live and ends with that report
- **evaluation tooling** (deterministic reference-SQL benchmark) and observability for the full workflow

The long-term goal is an **Autonomous Analytics Manager**; see [`PLAN.md`](PLAN.md) for the vision, milestones, and current status. `PLAN.md` is the source of truth for project direction.

## Repository layout

| Path | Purpose |
|---|---|
| `analytics-agent/` | The project home: MCP server, analytics agent, DB init scripts, tests |
| `PLAN.md` | Project plan, milestones, architectural decisions |
| `AGENTS.md` | Instructions for coding agents working in this repo |
| `.pi/` | The pi package declaration (`.pi/settings.json`) |
| `.devcontainer/` | VSCode Dev Container definition |

## Documentation

- Project setup, running the server and the web surface, and connecting a client: [`analytics-agent/README.md`](analytics-agent/README.md)
- Development workflow, conventions, and safety rules: [`AGENTS.md`](AGENTS.md)
- Roadmap and milestones: [`PLAN.md`](PLAN.md)

## Development environment

The project is developed inside a VSCode Dev Container providing Python 3.13, `uv`, Node.js, the `pi` coding agent, the Mistral Vibe CLI, tmux, and PostgreSQL as a service of the devcontainer's own compose stack (`postgres:5432`, data on the explicitly named `analytics-postgres` volume). There is no Docker daemon inside the container. Open the repo in VSCode and select **Dev Containers: Reopen in Container...**, or on a headless host use `devc analytics-agent` from `my-agent-setup`.

## Pi agent extensions

The pi extensions and skills come from [RRiboulet/my-agent-setup](https://github.com/RRiboulet/my-agent-setup), not from a vendored copy. The image clones the release recorded in `.devcontainer/my-agent-setup.resolved` to `/opt/pi-packages/my-agent-setup`, outside the persistent agent dir, and `postCreate.sh` points the container's own settings at that path. The release, like both agent CLIs, is resolved at build time by the vendored agent kit (`resolve-agent-versions.sh`, run by devcontainer.json's `initializeCommand`): the `.devcontainer/<subject>.version` files hold `latest` or an exact pin, and the ignored `.resolved` files record what this build installed — `pi-cli` from npm, `mistral-vibe` from PyPI, `my-agent-setup` from the newest stable release tag. `postCreate` fails if the running image carries a different release than the checkout records; the offline CI gate is `sh .devcontainer/check-agent-versions.sh`.

The review-triage policy comes from `.devcontainer/pi/review-triage.json` and is seeded into the container's agent dir only when that dir has no `review-triage.json` yet, so a fresh volume or another host gets the same judge and reviewers while an edit made inside a running container survives a rebuild.

The container does not share a pi volume or sessions with any other project. Sessions, trust, gh config and the review-triage policy stay on this project's private `pi-config` volume; auth and model catalogs do not — they are the deliberate exception, shared host-wide. Before the build, devcontainer.json's `initializeCommand` runs `.devcontainer/setup-shared-pi-state.sh`, which makes `~/.pi/shared-agent-state` on the host (relocatable with `PI_SHARED_STATE_DIR`, which `docker-compose.yml` follows) the single source of truth for `auth.json`, `models-store.json` and `models.json` — seeding the catalog from `.devcontainer/pi/models.json` only where the host had no independent claim — and `docker-compose.yml` bind-mounts that directory at `/shared-pi-state`; `postCreate.sh` then links the container's agent dir to it (`.devcontainer/link-shared-pi-state.sh`, backing up any private copy instead of overwriting it). Both shared-state scripts require a Linux host with GNU coreutils (`mv -T`, `readlink -f`, `cmp`) — the same VM that drives Docker; a BusyBox or macOS host fails loudly rather than linking incorrectly. Provider keys and `GH_TOKEN` still arrive from the host environment (`devc` sources `~/.config/devc/env`), and Vibe keeps no credentials at all — its state is environment-keyed only.

The package's `subagent` extension lets the main agent delegate isolated tasks to child pi processes that run in detached `tmux` sessions:

- `subagent` starts a child and returns immediately, so the main agent is **not blocked** and can launch more subagents or keep working. Runs execute concurrently (bounded by `PI_SUBAGENT_MAX_CONCURRENT`, default `4`).
- `subagent_status` inspects runs and their output; `subagent_wait` blocks for selected runs; `subagent_cancel` stops one; `subagent_clean` reaps finished tmux sessions/run dirs. While a run is live, `subagent_status` also reports the child's **activity phase** (`starting`/`active`/`waiting`/`done`) with its current scope and tool, read from a throttled snapshot the child writes next to its result file.
- Each run reports tokens/turns/cost parsed from the child session. `/subagents` opens a live dashboard with pane/output preview, cancel, and attach commands.
- Children default to the **OpenRouter** provider (inheriting the parent model), trust the project only when the parent does, and persist state under `~/.pi/agent/tmux-subagents/<session-id>/`. Finished tmux sessions auto-reap (`PI_SUBAGENT_AUTO_REAP`, default `true`); old run dirs are GC'd after `PI_SUBAGENT_GC_DAYS` (default `7`).
- Attach to a running child interactively with the printed `pi --attach-subagent <id>` command.

Relevant environment variables: `PI_SUBAGENT_MAX_CONCURRENT`, `PI_SUBAGENT_NOTIFY` (default `true`), `PI_SUBAGENT_KILL_ON_SHUTDOWN` (default `false`), `PI_SUBAGENT_AUTO_REAP` (default `true`), `PI_SUBAGENT_REAP_DELAY_MS`, `PI_SUBAGENT_GC_DAYS` (default `7`), `PI_SUBAGENT_PROVIDER`, `PI_SUBAGENT_MODEL`.

Besides `subagent`, the package provides the `answer`, `continue`, `goal`, `review`, `session-breakdown`, `repo-explorer` and `opencode-go-provider` extensions, and the shared `commit`, `github`, `librarian`, `native-web-search`, `tmux` and `update-changelog` skills.

The package keeps its own Node test suite (see `.pi/extensions/subagent/test/` in [RRiboulet/my-agent-setup](https://github.com/RRiboulet/my-agent-setup)); this repo's gate is the Python suite (`ruff format`, `ruff check`, `uv run pytest`).

## Mistral Vibe

The Vibe CLI installs beside pi from the recorded PyPI resolution, and its state is private to this project on the `analytics-agent-vibe-config` volume mounted at `~/.vibe` (`VIBE_HOME`) — config, sessions and trust, never credentials: `MISTRAL_API_KEY` arrives from the host environment through `containerEnv` like the pi providers' keys. The kit tracks the latest my-agent-setup release, which since v3.x ships no `--vibe` install mode and no `vibe-plugin/` (both retired upstream); one release still serves pi and Vibe: `postCreate.sh` seeds the volume idempotently (skills via the installer's `--user` mode, the routing snippet in `~/.vibe/AGENTS.md` via `--instructions`, the `my-agent-vibe` plugin linked only when a release ships one, `active_model = "zai-glm-5-3"` unless switched in here, trust for `/workspace`) from `$PI_PACKAGE`, the same baked release at `/opt/pi-packages/my-agent-setup` that the package declaration already verified against the checkout's record.
