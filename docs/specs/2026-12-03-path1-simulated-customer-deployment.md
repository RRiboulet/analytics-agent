# Path 1: Simulated Customer Deployment (FDE Portfolio)

## Objective

The analytics-agent is technically complete (M0–M8) but currently reads as a
system built for its own sake. For Forward Deployed Engineer hiring evidence,
it must read as a *deployment*: a customer with a vague, messy analytical
problem, and a shipped, evaluated system that solved it. Path 1 reframes the
existing V2 pipeline as that deployment story (same code, different framing)
and produces the first of the two case studies the FDE roadmap requires
(`docs/fde-portfolio-roadmap.md` Path 1, scope locked 2026-12-03).

## Current behavior

- The system exists and is measured: analyst benchmark 23/30 (24/30 before
  the token-cap fix), manager benchmark 6/6 scenarios, mean latency
  355.7–398 s per scenario, 4.00 MCP calls per analyst run (PLAN.md M8
  records, measured 2026-11-16/17 on `opencode`/`deepseek-v4.1-flash`).
- The public story is a build log: PLAN.md milestones and README explain
  what was built, not what a customer received.
- No customer brief, case study, or demo exists. Nothing frames the Olist
  dataset as a customer's business.

## Required behavior

1. A fictional customer brief (`docs/customer-brief.md`), written in the
   customer's voice: business context, stakeholders, and 6–10 deliberately
   vague, messy analytical questions of the kind FDEs actually receive (no
   table names, no schema hints). Explicitly marked fictional.
2. Every brief question is answered by a recorded run of the existing system
   (manager or analyst CLI with `--out`); the grounded report artifacts are
   committed under `docs/case-study/runs/`. Questions the system cannot
   answer are documented as such, honestly.
3. A case study (`docs/case-study.md`): vague brief → shipped system → what
   changed. It cites only measured numbers (PLAN.md M8 records), states
   failure modes (result-set mismatches, latency, the Langfuse Cloud
   trade-off), and links the brief and the run artifacts.
4. A 5-minute demo script (`docs/demo-script.md`): brief → manager run →
   evidence cards → grounded report, citing the exact commands to run.
5. The project introduction (README.md framing section + repo-root docs)
   leads with the deployment story and cross-links brief, case study, and
   roadmap.

## Non-goals

- No code or behavior changes (security layer, agent, manager, web untouched).
- No eval-harness extension (Path 2), no auth/container/cloud (Path 3), no
  React frontend (Path 5).
- No real-customer data: the second case study (anonymized real production
  write-up) belongs to Path 6 and is out of scope here.
- No public mirror or blog publishing; the secrets audit and publishing are
  prerequisites owned by Path 6.

## Constraints

- The SELECT-only SQL safety boundary narrative stays intact and accurate.
- Every number in the case study must trace to a recorded measurement
  (PLAN.md M8 / D007 / D005); no invented metrics.
- Recorded runs require a live provider (recorded baseline:
  `opencode`/`deepseek-v4.1-flash`) and the Olist database up; cost is
  roughly 6–7 minutes per manager scenario.
- The fictional customer must plausibly match the Olist Brazilian
  e-commerce domain.

## Design decisions

- Portfolio artifacts (brief, case study, demo script, run artifacts) live
  at the repo root under `docs/`, alongside the FDE roadmap; PLAN.md
  remains the engineering source of truth.
- Run artifacts committed as the demo evidence instead of producing a video
  now; the 5-minute demo is a script plus committed reports, and any video is
  recorded later from the script.
- Customer identity: a fictional Brazilian marketplace operator, name chosen
  by the implementer and marked as fictional.

## Test seams

No new seams. Recorded runs reuse the existing public entrypoints:
`python -m app.manager --out …` and `python -m app.agent`, the same surfaces
M8 validated. Prior art: the M8 live validation and the manager benchmark
used exactly these.

## Acceptance criteria

- [x] B1: `docs/customer-brief.md` exists, is marked fictional, and contains
      6–10 vague business questions with no schema hints.
- [x] B2: every brief question has a committed run artifact (grounded
      report) or an honest "system cannot answer" note, under
      `docs/case-study/runs/`.
- [x] B3: the case study cites only measured numbers, states limits and
      failure modes, and links the brief and run artifacts.
- [x] B4: the demo script names the exact commands and the 5-minute narrative.
- [x] B5: README/intro framing updated and cross-links all Path 1 artifacts.
- [x] B6: no code changes, and `uv run pytest -q` from `analytics-agent/` still
      reports 530 passed, 1 skipped; `ruff check .` clean.

## Verification

- Read-through against each numbered behavior (all criteria are
  documentation-checkable).
- `uv run pytest -q` and `ruff check .` from `analytics-agent/` prove no code
  drift.
- Manual spot-run of one brief question through the manager CLI to confirm
  the demo script's commands work as written.

## Open assumptions

- Fictional customer name/persona: implementer chooses; the user can rename.
  Low risk.
- Video vs script: the roadmap says "5-minute demo"; this milestone assumes
  script + committed artifacts suffice, with video recorded later. The user
  confirms.
- Recorded runs need provider API access and the DB up; if unavailable, the
  existing M8 measurement records can be cited instead of new runs. The user
  confirms.
