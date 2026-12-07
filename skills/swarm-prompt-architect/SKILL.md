---
name: swarm-prompt-architect
description: >-
  Design, audit, and generate goal-locked, high-throughput Antigravity /goal and /swarm
  prompts backed by 12-hour and controlled double-blind A/B benchmark findings. Activate
  whenever the user asks to write, draft, refine, or review a /swarm or /goal prompt,
  wants their swarm to finish completely without stopping early, needs to choose between
  /goal (Tier G), /swarm (Tier S/M), /goal /swarm + run_workflow (Tier L), and /teamwork,
  asks how to pair models (e.g., Gemini 4 Neon lead + Gemini 4 Hydrogen workers), or wants
  to prevent early exits, coordinator bottlenecks, parallel Git merge conflicts, post-backlog
  stalls, and token waste in a multi-agent run.
---

# Swarm Prompt Architect

Turn any goal or repository backlog into a sharp, goal-locked, failure-resistant Antigravity `/goal` or `/swarm` prompt grounded in multi-agent benchmark evidence (Kaz Sato's 12-hour Antigravity benchmark, [`agy-swarm-playbook`](https://github.com/kazunori279/agy-swarm-playbook), and our controlled 4-suite double-blind A/B validation).

> **Boundary:** Do **not** call the `swarm` tool on your own unless the user explicitly invoked `/swarm`. This skill informs, audits, and generates `/goal`, `/swarm`, and `/goal /swarm` prompts plus pre-flight repo checklists so the user can launch cleanly and finish 100%.

## Workflow

### Step 0: Audit Target Repo Readiness (Zero-Token Preflight)

Before drafting a prompt for an existing repository, run the zero-token readiness probe against the target workspace:

```bash
bash "<skill-dir>/scripts/audit-repo-readiness.sh" "<target-repo-path>"
```

Use its output to ground the prompt in real facts: exact `verify` / `verify-fast` / `verify-live` commands across both `Makefile` and `package.json`, stub `echo` targets, whether `AGENTS.md` and `spec/` exist, GitHub or local backlog counts, open remote PR branches, shared-DB `.env*` hazards, prompt/schema files requiring live checks, and whether `ready.sh` / `claim.sh` / `land.sh` / `land-tier-m.sh` scripts are already present.

### Step 1: Run the Mode, Launch & Model Gate

Never default to a giant `/swarm` when a simpler mode wins on cost, speed, or reliability. Consult [references/benchmark-data.md](./references/benchmark-data.md) and recommend the right tier upfront:

| Tier / Mode | Launch Command | Best Fit | Benchmark Signal |
| :--- | :--- | :--- | :--- |
| **Tier G — Single-Agent `/goal`** | `/goal` | Focused sequential build, `<4` tasks, tight budget, single-file or tightly coupled refactor | Reaches ~97–98% of top swarm UX at **~12% of the token cost** (`1.0×`), though ~3× slower on large backlogs and higher QA miss rate without an independent reviewer. |
| **Tier S — Read-Only Swarm** | `/swarm` | 5–20 min parallel **read-only** work: spec audit, multi-angle bug hunt, large diff review | Uses native `swarm{action:"add"}` + `workspace: "inherit"`; **2.0× faster** with `<=20`-line worker handoffs and zero recall loss. |
| **Tier M — Scoped Sprint** | `/goal /swarm` *(default)* | 30–120 min, 4–15 well-defined code tasks | Uses native `swarm{action:"add"}` + isolated worktrees/branches, dedicated non-coding reviewer, portable `land-tier-m.sh` short-lock merge, and a hard **Goal & Exit Gate** so it finishes 100% unattended. *(Drop `/goal` only if the user explicitly wants mid-run check-ins.)* |
| **Tier L — Backlog Engineering Team** | `/goal /swarm` + `run_workflow` | 2–12+ hour backlog-driven engineering team (15–100+ issues) | **3× faster** to UX 80 (2h49m vs 9h20m), highest UX (82.8) and code quality (91.1), 0 merge conflicts when state & merge mechanics are scripted. |
| **Adding `/teamwork`** | — | Huge multi-milestone initiatives only | +24% token spend for marginal tech-debt reduction (21% → 17.5%) and no UX gain on a ~92-issue backlog. |

**Tool Scope Rule:** Tier S and Tier M use native `/swarm` (`swarm{action:"add"}`) exclusively; reserve `run_workflow` for Tier L periodic discovery sweeps (Law #4) or scripted fan-out pipelines so workers never waste time probing `run_workflow` during Tier M sprints.

**Default Model Pairing (Best Speed / Cost / Quality Ratio):**
- **Coordinator + Reviewer:** **Gemini 4 Neon** (low coordinator token share ~5%, keeps workers fed, catches subtle regressions and fake data).
- **Issue / Coding Workers:** **Gemini 4 Hydrogen** (35% lower total cost than all-Neon, fastest time to UX 80 at 3h53m, lowest tech debt 14.4%, 94.2 code quality).
- Use **All-Neon** only when squeezing maximum raw quality matters more than budget; avoid **Hydrogen as Coordinator** (causes worker idling and higher QA miss rates).

### Step 2: Enforce the 11 Benchmark-Proven Swarm Laws

Every Tier M or Tier L prompt you draft or audit **must** address these rules (Tier G enforces Laws #8, #9, and #11; Tier S enforces Laws #3, #10, and #11):

1. **Externalize State Off the Board.** Put tasks, priorities (`P0`/`P1`/`P2`, `regression`, `owner-request`), dependencies (`Blocked by: #N`), and locks (`claimed:<worker>`) in an external tracker (e.g., GitHub Issues), never in the coordinator's context window or chat history. Keep board posts to strict one-line signals (`[review] #N branch`, `[reviewed] #N approve`, `[merged] #N summary`, `[idle]`, `[retire]`), cutting board context bloat by ~90%.
2. **Script Mechanics; Reserve Models for Judgment.** Workers self-claim via deterministic scripts (`ready.sh` + atomic label-and-reread `claim.sh`) and land via `land.sh` / `land-tier-m.sh`. LLM-managed task assignment and merge queues stalled runs for 100+ minutes and caused 47/84 merge conflicts with silent code loss.
3. **Keep the Coordinator Strictly Non-Coding & Thin.** The coordinator ONLY ramps/caps/retires workers, unsticks stalled blockers (>20–30 min), launches discovery sweeps, cleans up `claimed:` labels on kill, and enforces the final Goal & Exit Gate. It never writes code, runs tests, merges branches, pastes long logs onto the board, or broadcasts `@all`.
4. **Separate Fixing (`/swarm`) from Finding (`run_workflow`).** Swarms clear backlogs well but stall once seed issues end. Pair Tier L runs with a rate-limited `run_workflow` discovery sweep (at most every **80 min**, or **30 min** when idle; cap ~15 new issues/hr) that tests the live app/CLI/API and files new tickets.
5. **Dedicated Non-Coding Reviewer (`workspace: "inherit"`).** Workers never self-merge. One reviewer (add `reviewer-2` above 10 active workers) diffs `origin/main...origin/<branch>` against `spec/` and `AGENTS.md`, rejecting fake/fallback data, test-detecting branches in `src/`, missing tests, and unverified LLM/live-API edits.
6. **Review Before Lock → Quick Smoke Inside Lock → Full Verify After Push.** Never hold a merge lock during review or slow E2E suites. Rebase onto `main` and run full `verify` *before* taking the lock; use the macOS+Linux portable atomic-`mkdir` lock in `<skill-dir>/scripts/land-tier-m.sh` (do not assume Linux `flock` exists on macOS) to run only a fast smoke check (<60s, built from past outages) + push; release immediately; then re-run full `verify` on a clean `origin/main` archive and file a `P1` `regression` immediately if red. When `>=3` parallel Tier M tasks wire into the same shared hub file (e.g., `index.js`, `router.ts`), land a tiny Wave-0 scaffold or stage integration cleanly so Wave-2 reuses Wave-1 factories without N-way rebase churn.
7. **Ramp Up, Cap, Retire, Switch Models & Unstick.** Never spawn the full team at `t=0` (burst-spawning 27 workers burned 35% of a 12-hour budget in hour 1 and triggered 429 storms). Ramp **<= 12 initial workers**, **+6 every 10 minutes** while quota stays healthy, **cap at 30 total agents** (~20 during sweeps). Retire and replace workers after **5 landed issues** to prevent compaction drift. On low-quota warnings or sustained HTTP 429s, pause ramp-up and switch waiting workers smoothly via `swarm{action:"model"}` rather than killing and re-spawning them cold. Reassign any approved branch unmerged after **20–30 minutes** to a fresh worker solely to land it (not re-implement).
8. **Verify Real Model / Live Service Decisions.** Unit tests with mocked LLMs/APIs/CLIs hide prompt, schema, and parser regressions. Require workers touching prompts, tool schemas, CLI flags, or parsers to run a real live check (`>= 3` runs across varied inputs, with `NODE_ENV` unset or `production`) and post the pass count (`live=P/T`); instruct the reviewer to reject without that evidence.
9. **Judge Visually with Fresh Eyes in an Isolated Environment.** DOM-exists assertions miss blank maps and broken layouts. Use screenshots judged by a non-author agent, and always point agents at an isolated deployment/database—never shared production data.
10. **Skip LLM `@monitor` Watchdogs on Long Runs.** Antigravity's built-in LLM `@monitor` burned 12% of total tokens while catching zero real stalls. Prefer zero-token external scripts/logs (`events.jsonl` / `swarm-dash`) for health alerts.
11. **Lock a Verifiable Goal Contract & No-Early-Exit Gate (With Safe Escape Hatch).** Every prompt **must** include a machine-checkable `## Goal & Exit Gate` defining exact commands, clean-git invariants, and a **whole-goal final verifier pass** on merged `main`. The coordinator/agent must **never** pause mid-run for confirmation, never return partial progress when a check fails, and must auto-bounce rejections or replace stalled workers until 100% of exit criteria pass. To prevent infinite quota burn on impossible specs, define an explicit **Safe Escape Hatch**: stop early *only* on a hard external blocker (missing secrets/credentials, unreachable host, zero quota across all fallback models, destructive prod action needing approval, or **3 consecutive failed repair cycles** on the exact same blocker — outputting a crisp Blocker Report instead of pretending completion).

### Step 3: Draft or Audit the Prompt

Load [references/prompt-templates.md](./references/prompt-templates.md) and adapt the matching template (**Tier G, S, M, or L**) to the user's repo:

- **When drafting a new prompt:**
  1. If the user's finish line is ambiguous and cannot be inferred from the repo's verify commands/spec, ask **1 crisp clarifying question** before finalizing: *"What concrete command or observable outcome proves this goal is 100% finished?"*
  2. State the recommended **Tier**, **Launch Command** (`/goal`, `/swarm`, or `/goal /swarm`), and **Model Pairing** in 2–3 lines with the rationale.
  3. List any **missing repo prerequisites or hazards** found by `audit-repo-readiness.sh` (e.g., missing `AGENTS.md`, missing fast vs full verify split, `echo` stub targets, shared staging DB in `.env*`, open remote PR branches, or missing landing scripts).
  4. Output a **copy-paste-ready prompt** inside a fenced block, tailored with the repo's real commands, issue labels, spec paths, pool limits, and a concrete **`## Goal & Exit Gate (Do Not Stop Early)`** block.
  5. For Tier M sprints, point directly to `<skill-dir>/scripts/land-tier-m.sh` (macOS + Linux portable); for Tier L runs needing turnkey GitHub-issue scripts (`ready.sh`, `claim.sh`, `land.sh`, `ux_sweep.py`, `swarm-dash`), offer to scaffold them or point to [`kazunori279/agy-swarm-playbook`](https://github.com/kazunori279/agy-swarm-playbook).

- **When auditing an existing prompt:**
  Score the prompt against these **instant red flags** and return a concrete rewritten version:
  - Missing machine-verifiable **Goal & Exit Gate** (vague finish condition or no final whole-goal verification on merged `main`)
  - Missing **No-Early-Exit & Safe Escape Hatch** rules (coordinator can pause mid-run, declare partial victory, or loop forever on an impossible blocker)
  - Coordinator asked to write code, resolve conflicts, or hold the task list in memory
  - Workers modifying the same workspace (`inherit` instead of isolated branches/worktrees) or self-merging without review
  - `>=3` parallel workers editing the same shared hub file with no Wave-0 scaffold or integration plan
  - No ramp-up / worker retirement cap / `swarm{action:"model"}` quota fallback / stuck-approval takeover
  - Using `@all` broadcasts or verbose board reports instead of 1-line signals
  - Enabling `@monitor` on a multi-hour run
  - Testing live LLM/API/CLI behavior only with mocks or `NODE_ENV=test`
  - No discovery loop (`run_workflow`) on a multi-hour run after seed tasks finish

## Reference Files & Scripts

- [references/benchmark-data.md](./references/benchmark-data.md) — 12-hour Antigravity benchmark data + our controlled 4-suite double-blind A/B validation results.
- [references/prompt-templates.md](./references/prompt-templates.md) — Ready-to-customize **Tier G (`/goal`)**, **Tier S**, **Tier M (`/goal /swarm`)**, and **Tier L (`/goal /swarm` + `run_workflow`)** templates, Goal & Exit Gate blocks, one-line board protocol, and 5-point Reviewer Rejection Checklist.
- [scripts/audit-repo-readiness.sh](./scripts/audit-repo-readiness.sh) — Zero-token preflight check for any target repository (dual Makefile/package.json, stub detection, local backlog probe, shared-DB/prompt/PR hazards).
- [scripts/land-tier-m.sh](./scripts/land-tier-m.sh) — macOS + Linux portable atomic-`mkdir` short-lock landing script with JSONL telemetry and clean post-push archive verification.
