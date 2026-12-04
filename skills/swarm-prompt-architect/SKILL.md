---
name: swarm-prompt-architect
description: >-
  Design, audit, and generate high-throughput Antigravity /swarm prompts backed by
  12-hour multi-agent benchmark findings. Activate whenever the user asks to write,
  draft, refine, or review a /swarm prompt, wants to choose between /goal, /swarm,
  /swarm + run_workflow, and /teamwork, asks how to pair models (e.g., Gemini 4 Neon
  lead + Gemini 4 Hydrogen workers), or wants to prevent coordinator bottlenecks,
  parallel Git merge conflicts, post-backlog stalls, and token waste in a multi-agent run.
---

# Swarm Prompt Architect

Turn any goal or repository backlog into a sharp, failure-resistant Antigravity `/swarm` prompt grounded in 12-hour multi-agent benchmark evidence (originally measured by Kaz Sato in *Agent swarm development with Antigravity, Part 2* and the Apache-2.0 [`agy-swarm-playbook`](https://github.com/kazunori279/agy-swarm-playbook)).

> **Boundary:** Do **not** call the `swarm` tool on your own unless the user explicitly invoked `/swarm`. This skill informs, audits, and generates `/swarm` prompts and pre-flight repo checklists so the user can launch `/swarm` cleanly.

## Workflow

### Step 0: Audit Target Repo Readiness (Zero-Token Preflight)

Before drafting a `/swarm` prompt for an existing repository, run the zero-token readiness probe from the target workspace:

```bash
bash "<skill-dir>/scripts/audit-repo-readiness.sh" "<target-repo-path>"
```

Use its output to ground the prompt in real facts: exact `verify` / `verify-fast` / `verify-live` commands, whether `AGENTS.md` and `spec/` exist, open GitHub issue counts, priority/dependency labels, and whether `ready.sh` / `claim.sh` / `land.sh` scripts are already present.

### Step 1: Run the Mode & Model Gate

Never default to a giant `/swarm` when a simpler mode wins on cost or reliability. Consult [references/benchmark-data.md](./references/benchmark-data.md) and recommend the right tier upfront:

| Tier / Mode | Best Fit | Benchmark Signal |
| :--- | :--- | :--- |
| **Single-agent `/goal`** | Focused sequential build, budget-sensitive work, small backlog | Reaches ~97–98% of top swarm UX at **~12% of the token cost** (1.0×), though ~3× slower to reach high UX and higher QA miss rate without a reviewer. |
| **Tier S — Plain `/swarm`** | 5–20 min parallel **read-only** work: spec audit, multi-angle bug hunt, large diff review | Works out of the box with `workspace: "inherit"`, zero external scripts needed. |
| **Tier M — Scoped `/swarm` Sprint** | 30–120 min, 4–15 well-defined code tasks | Needs `workspace: "share"`, explicit branch-per-task isolation, a dedicated non-coding reviewer, and rebase-before-merge. |
| **Tier L — Playbook `/swarm` + `run_workflow`** | 2–12+ hour backlog-driven engineering team | **3× faster** to UX 80 (2h49m vs 9h20m), highest UX (82.8) and code quality (91.1), 0 merge conflicts when state & merge mechanics are scripted. |
| **Adding `/teamwork`** | Huge multi-milestone initiatives only | +24% token spend for marginal tech-debt reduction (21% → 17.5%) and no UX gain on a ~92-issue backlog. |

**Default Model Pairing (Best Speed / Cost / Quality Ratio):**
- **Coordinator + Reviewer:** **Gemini 4 Neon** (low coordinator token share ~5%, keeps workers fed, catches subtle regressions and fake data).
- **Issue / Coding Workers:** **Gemini 4 Hydrogen** (35% lower total cost than all-Neon, fastest time to UX 80 at 3h53m, lowest tech debt 14.4%, 94.2 code quality).
- Use **All-Neon** only when squeezing maximum raw quality matters more than budget; avoid **Hydrogen as Coordinator** (causes worker idling and higher QA miss rates).

### Step 2: Enforce the 10 Benchmark-Proven Swarm Laws

Every Tier M or Tier L `/swarm` prompt you draft or audit **must** address these rules:

1. **Externalize State Off the Board.** Put tasks, priorities (`P0`/`P1`/`P2`, `regression`, `owner-request`), dependencies (`Blocked by: #N`), and locks (`claimed:<worker>`) in an external tracker (e.g., GitHub Issues), never in the coordinator's context window or chat history. Keep board posts to strict one-line signals (`[review] #N branch`, `[reviewed] #N approve`, `[merged] #N summary`, `[idle]`, `[retire]`).
2. **Script Mechanics; Reserve Models for Judgment.** Workers self-claim via deterministic scripts (`ready.sh` + atomic label-and-reread `claim.sh`) and land via `land.sh`. LLM-managed task assignment and merge queues stalled runs for 100+ minutes and caused 47/84 merge conflicts with silent code loss.
3. **Keep the Coordinator Strictly Non-Coding & Thin.** The coordinator ONLY ramps/caps/retires workers, unsticks stalled blockers (>30 min), launches discovery sweeps, and cleans up `claimed:` labels on kill. It never writes code, runs tests, merges branches, pastes long logs onto the board, or broadcasts `@all`.
4. **Separate Fixing (`/swarm`) from Finding (`run_workflow`).** Swarms clear backlogs well but stall once seed issues end. Pair long runs with a rate-limited `run_workflow` discovery sweep (at most every **80 min**, or **30 min** when idle; cap ~15 new issues/hr) that tests the live app/CLI/API and files new tickets.
5. **Dedicated Non-Coding Reviewer (`workspace: "inherit"`).** Workers never self-merge. One reviewer (add `reviewer-2` above 10 active workers) diffs `origin/main...origin/<branch>` against `spec/` and `AGENTS.md`, rejecting fake/fallback data, test-detecting branches in `src/`, missing tests, and unverified LLM/live-API edits.
6. **Review Before Lock → Quick Smoke Inside Lock → Full Verify After Push.** Never hold a merge lock during review or slow E2E suites. Rebase onto `main` and run full `verify` *before* taking `flock`; run only a fast smoke check (<60s, built from past outages) inside the lock; push; release immediately; then re-run full `verify` on `main` and file a `P1` `regression` immediately if red.
7. **Ramp Up, Cap, Retire, and Unstick.** Never spawn the full team at `t=0` (burst-spawning 27 workers burned 35% of a 12-hour budget in hour 1 and triggered 429 storms). Ramp **<= 12 initial workers**, **+6 every 10 minutes** while quota stays healthy, **cap at 30 total agents** (~20 during sweeps). Retire and replace workers after **5 landed issues** to prevent compaction drift. Reassign any approved branch unmerged after **30 minutes** to a fresh worker to land (not re-implement).
8. **Verify Real Model / Live Service Decisions.** Unit tests with mocked LLMs/APIs hide prompt and tool-argument regressions. Require workers touching prompts, tool schemas, or argument parsers to run a live check (`>= 3` runs across varied wordings) and post the pass count on the issue; instruct the reviewer to reject without that evidence.
9. **Judge Visually with Fresh Eyes in an Isolated Environment.** DOM-exists assertions miss blank maps and broken layouts. Use screenshots judged by a non-author agent, and always point agents at an isolated deployment/database—never shared production data.
10. **Skip LLM `@monitor` Watchdogs on Long Runs.** Antigravity's built-in LLM `@monitor` burned 12% of total tokens while catching zero real stalls. Prefer zero-token external scripts/dashboards (e.g., `swarm-dash` or local JSONL event logs) for health alerts.

### Step 3: Draft or Audit the Prompt

Load [references/prompt-templates.md](./references/prompt-templates.md) and adapt the matching template (Tier S, M, or L) to the user's repo:

- **When drafting a new `/swarm` prompt:**
  1. State the recommended **Tier** and **Model Pairing** in 2–3 lines with the rationale.
  2. List any **missing repo prerequisites** found by `audit-repo-readiness.sh` (e.g., missing `AGENTS.md`, missing fast vs full verify split, no isolated staging env, or missing `ready.sh`/`claim.sh`/`land.sh` scripts for Tier L).
  3. Output a **copy-paste-ready `/swarm` prompt** inside a fenced block, tailored with the repo's real commands, issue labels, spec paths, and pool limits.
  4. For Tier L runs where the user wants turnkey scripts (`claim.sh`, `land.sh`, `ready.sh`, `ux_sweep.py`, `swarm-dash`), offer to scaffold them or point directly to [`kazunori279/agy-swarm-playbook`](https://github.com/kazunori279/agy-swarm-playbook).

- **When auditing an existing `/swarm` prompt:**
  Score the prompt against these **instant red flags** and return a concrete rewritten version:
  - Coordinator asked to write code, resolve conflicts, or hold the task list in memory
  - Workers modifying the same workspace (`inherit` instead of `share`) or self-merging without review
  - No ramp-up / worker retirement cap / 30-min stuck-approval takeover
  - Using `@all` broadcasts or verbose board reports instead of 1-line signals
  - Enabling `@monitor` on a multi-hour run
  - Testing live LLM/API behavior only with mocks
  - No discovery loop (`run_workflow`) on a multi-hour run after seed tasks finish

## Reference Files

- [references/benchmark-data.md](./references/benchmark-data.md) — Mode comparisons, model pairing metrics, and quantified failure modes from the 12-hour Antigravity benchmark.
- [references/prompt-templates.md](./references/prompt-templates.md) — Ready-to-customize Tier S, Tier M, and Tier L `/swarm` prompts, worker/reviewer briefs, and the one-line board protocol.
- [scripts/audit-repo-readiness.sh](./scripts/audit-repo-readiness.sh) — Zero-token preflight check for any target repository before launching `/swarm`.
