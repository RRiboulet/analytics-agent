# FDE Portfolio Roadmap — Analytics Agent → Forward Deployed Engineer (Europe)

Purpose: steer this project so that within 6–12 months it functions as hiring
evidence for Forward Deployed Engineer (FDE) roles in Europe. This document is
the source of truth for the portfolio objective; engineering milestones remain
in `PLAN.md`.

## 1. What European FDE job postings ask for (research, Nov 2026)

Employers hiring in Europe:

* **Mistral AI (Paris)** — "Applied AI, Forward Deployed Engineer": embed with
  enterprise customers, translate requirements into agentic solutions, join
  pre-sales calls, build on the Mistral stack.
* **OpenAI Deployment Company (London)** — FDE function spun out as a
  consultancy (~150 FDEs, partly via the Tomoro4 acquisition).
* **Anthropic (Europe)** — FDE roles plus the Frontier Academy residency that
  trains engineers employed by customers/consultancies.
* **Palantir (London/Berlin)** — the European origin of the role; lowest bar
  (1+ years experience) and pay band $135k–200k.
* **European startups** (e.g. German enterprise/public-sector, Dutch
  construction-tech): RAG, agents, evals, vector DBs, CI/CD, observability,
  OIDC/SAML, security/compliance; several require native/near-native German or
  Dutch.

Skill profile (Bloomberry analysis of ~1,000 postings): Python 66%,
TypeScript 35%, AWS 32%, AI agents 35%, LLM experience 31%; plus SQL, data
pipelines, RAG, evaluation frameworks, deployment.

Two honest realities:

1. **Seniority skews senior.** Of 738 tracked ads, 98 Senior / 27 Lead / 19
   Manager vs a handful of junior/associate. Junior entry happens mainly via
   adjacent roles: AI Deployment Strategist, Solutions Engineer, AI-consultancy
   positions — converting internally.
2. **Local language matters** in much of the EU market. English-only
   candidates compete best in remote-first, Paris/London, or
   solutions-engineer-adjacent roles.

The hiring signal that repeats everywhere: *demonstrate that you can take a
vague problem and turn it into a working, evaluated system* — two or three
projects where you took a real process, built an AI system for it, and can show
what changed.

Sources: Pragmatic Engineer (newsletter.pragmaticengineer.com/p/forward-deployed-engineers),
Matcha EU FDE job board (matcha.fm/jobs/forward-deployed-engineer/eu), Mistral
FDE postings (indexventures.com/startup-jobs/mistral/), Tenth Revolution FDE
tracker (blog.tenthrevolution.com/what-is-a-forward-deployed-engineer),
FDE career roadmaps (dev.to/manduks, aischool.de/en/resources/forward-deployed-engineer).

## 2. Where this project already stands

Much of the FDE toolkit is already built (see PLAN.md status):

* MCP capability boundary with a tested SELECT-only SQL safety layer (V1).
* Realistic Olist relational database, reproducible via Docker (M1).
* MCP analytics capabilities incl. metadata retrieval, pgvector (M2/M3).
* LangGraph analyst + manager with bounded retries, evidence records,
  groundedness gate (M4/M7).
* Observability end-to-end via Langfuse, fail-open (M5).
* Evaluation harness: 30-case analyst benchmark, 6-scenario manager benchmark,
  deterministic judges, real call-count accounting (M6/M7.6/M8).
* Web surface: `POST /api/run` → SSE → live pipeline rendering with queued
  concurrency (M8).

What is missing for the FDE story: framing as a customer deployment, a public
evaluation story, enterprise hardening (auth, audit, cloud), a TypeScript/React
frontend, and a repeatable "onboard a new customer dataset" path.

## 3. The six transformation paths

### Path 1 — Reframe V2 as a simulated customer deployment
Write a realistic "customer brief" with vague, messy analytical questions for
the Olist dataset; the existing discover → SQL → validate → iterate →
evidence-based-answer pipeline becomes the deployment story. Deliverable: a
written case study (vague brief → shipped system → what changed) + a 5-minute
demo. Cheapest change: same code, different framing.
Signal: "embed with customers, understand their domain, co-develop solutions
in undefined problem spaces" (OpenAI's own wording).

### Path 2 — Publish the evaluation story
The eval harness exists (M6/M7.6) but is internal. Extend it into a public,
quotation-ready artifact: benchmark report in the repo, regression gate in CI,
a page/section that states accuracy, cost (MCP calls), latency and failure
modes honestly.
Signal: "turning field judgments into evals" — the single biggest
differentiator between a demo and a deployed system.

### Path 3 — Enterprise hardening: audit, deployment, cloud (locked scope)
Add structured audit logging to the web/API surface, containerize the app,
and deploy with infrastructure-as-code (Terraform) to LocalStack (AWS
emulated). The read-only SQL boundary stays the formally presented security
story; a static token authenticates access and is documented as the upgrade
path to OIDC — full OIDC is explicitly out of scope.
Signal: the security/compliance + CI/CD + observability stack that appears
verbatim in German/Dutch postings; OpenAI's "audit evidence for regulated
launches".

### Path 4 — "Deploy to a new customer in one command" (locked scope)
Arbitrary-CSV auto-onboarding, reachable from BOTH a one-command `onboard`
CLI and an upload view in the React SPA. Minimal floor: schema inference →
parameterized bulk load → existing introspection + pgvector metadata
bootstrap → answering questions day one; domain prompt tuning stays a
documented manual step. A single active onboarded-dataset slot (Olist
remains the built-in default). Ingestion is a separate validated write path
that never executes user SQL — the SELECT-only safety layer and its tests
remain untouched. Validated against one curated EU-flavored second dataset
committed as a fixture. Deliverable: deployment guide + video.
Signal: Anthropic's "identify and codify repeatable deployment patterns";
proves the undefined-problem-space skill and is the most demo-friendly
artifact.

### Path 5 — Vite + React + TypeScript SPA (locked scope)
A Vite + React + TypeScript SPA REPLACING the current static HTML page,
consuming the existing `POST /api/run` SSE contract: question submission,
live pipeline view (evidence cards, verdicts, follow-up round, rejected
reports), run history. Built assets are served from the same FastAPI app
(single container) — the backend contract already exists and is tested.
Signal: TypeScript in 35% of FDE postings; "build customer-facing surfaces on
top of a platform" is the job description in one sentence.

### Path 6 — The human layer: public write-up + direct applications (locked)
Write the project up publicly (case-study blog after a secrets audit: the
fictional Olist brief + one fully anonymized real production write-up), then
apply directly for mid-level FDE roles at the researched employers. The
junior-adjacent strategy (AI Deployment Strategist / Solutions Engineer /
Anthropic Frontier Academy) is dropped entirely.
Signal: mid-level direct applications match the demonstrated-skill profile;
the public write-up is the hiring evidence.

## 4. Sequencing (6–12 months)

* **Months 1–3:** Path 1 + Path 2 (highest signal per hour; both extend
  finished M-milestones).
* **Months 4–6:** Path 5 (React/TS frontend) + Path 3 (hardening), in
  parallel where possible.
* **Months 7–12:** Path 4, then Path 6 ongoing (both kept — locked 2026-12-03).
* Principle: two strong case studies beat six shallow ones.

## 5. Ground alignment record (2026-12-03)

A grilling session (25 questions) locked the roadmap scope; the ground task
has been executed. What it established:

**Security inventory — the truthful Path 3 baseline:**

* Done and tested: the SELECT-only SQL safety layer (PLAN.md §12;
  `app/sql_safety.py`; `db/init/03_readonly_role.sql`; read-only role
  `olist_readonly`).
* Absent: auth, audit logging, cloud deployment.

**Provider facts (recorded in PLAN.md decisions D005/D007):**

* Observability is Langfuse (cloud default, self-host hatch via
  `LANGFUSE_HOST`) — LangSmith is not used.
* The provider line evolved llamacpp → openrouter → opencode; live
  validation ran on `opencode`/`deepseek-v4.1-flash`: 24/30 then 23/30
  analyst benchmark (after the token-cap fix), 6/6 manager.

**Locked decisions:**

* Positioning: mid-level direct applications; remote-first English +
  French acceptable; Mistral Paris prime target.
* ~12 h/week effort budget.
* Public GitHub mirror + case-study blog after a secrets audit.
* LocalStack only for now; no live deployment until applications go out.
* Keep all six paths; sequencing 1+2 → 5+3 → 4 → 6 ongoing.
* CI: minimal GitHub Actions — `ruff check` + `uv run pytest`; DB
  integration tests self-skip.
* Eval report: dated committed artifact with a reproduction command; CI
  runs the deterministic suite only.
* Case studies: fictional Olist brief + one fully anonymized real
  production write-up.
* Add a `mistral` provider following the existing provider pattern.

## 6. Next step

The grilling session completed on 2026-12-03 and the ground task has been
executed. Next step: Path 1 (simulated customer deployment framing)
together with Path 2 (public eval story) in months 1–3, before any
React/hardening work. No new milestone should be implemented without an
explicit request.
