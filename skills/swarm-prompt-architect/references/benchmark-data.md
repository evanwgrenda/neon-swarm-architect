# 12-Hour Antigravity Swarm Benchmark Data

Synthesized engineering metrics and failure-mode evidence from Kaz Sato's 12-hour autonomous coding benchmark (*Agent swarm development with Antigravity, Part 2*, Google Cloud Community, Dec 2026) and the companion Apache-2.0 repository [`kazunori279/agy-swarm-playbook`](https://github.com/kazunori279/agy-swarm-playbook).

> **Testbed Context:** 12-hour runs inside an isolated VM (cap: 30 concurrent agents) starting from a minimal web app scaffold + 92 pre-seeded GitHub issues (50 bugs, 39 features, 3 docs/cleanup) with priority labels, dependency links, and live-API tags. Scored externally via periodic simulated owner check-ins, independent QA verification of every closed issue, and hourly browser E2E UX audits (0–100 scale; run-to-run variance ~2–3 UX points).

---

## 1. Execution Mode Comparison (Same Model, up to 30 Agents)

| Mode | Time to UX 80 (3-audit avg) | Final 3-Audit UX Avg | Closed Issues | Code Quality | Relative Token Cost | Key Takeaway |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **Raw `/swarm` (unmodified)** | Did not reach | 65.8 | Lower | Lower | High | Stalled on coordinator bottlenecks, merge collisions, and post-backlog idle time. |
| **Single-agent `/goal`** | 9h 20m | 80.8 | Lower | 73.7 | **1.0×** (~12% of top swarm) | Best cost efficiency (97–98% of top UX), but >3× slower and highest independent QA failure rate (43.8%). |
| **Playbook-tuned `/swarm`** | **2h 49m** | 81.0 | High | High | ~8–9× | ~3× faster to UX 80 once state, self-claiming, and merge lock were scripted. |
| **`/swarm` + `run_workflow` sweeps** | Fast (~3–4h) | **82.8** (81–83 range) | **143** | **91.1** | ~10.2× total (~9.3×/issue; ~6× mixed models) | Best overall quality, stability, and throughput; sweeps kept finding bugs after seed issues closed. |
| **`/swarm` + `run_workflow` + `/teamwork`** | Similar | ~82.8 (no gain) | Similar | Tech debt 17.5% vs 21.0% | +24% vs above | Marginal tech-debt reduction; reserve `/teamwork` for much larger multi-milestone projects. |

---

## 2. Model Pairing Comparison (Under `/swarm` + `run_workflow`)

Quality across all five model setups fell within a tight UX band (**81.9–83.5**), within run-to-run noise. Model selection primarily drives **velocity, token cost, worker utilization, and defect rate**:

| Model Configuration | Time to UX 80 | Final UX | Code Quality / Tech Debt | Cost & Defect Profile | Recommended Use |
| :--- | :---: | :---: | :---: | :--- | :--- |
| **Gemini 4 Neon lead + Gemini 4 Hydrogen workers** | **3h 53m** (fastest) | High (~82–83) | **94.2 quality / 14.4% debt** (lowest debt) | **35% cheaper** than all-Neon | **Default recommendation** for most multi-hour swarms. |
| **All-Neon** | 4h 41m | **83.5** (highest) | **94.6 quality** | ~2/3 of Carbon's cost; 13 reopened issues | Maximum raw quality when budget is secondary. |
| **All-Hydrogen** | 4h 30m | 81.9 | Lower | **1/3 of Neon's cost** (4s median latency); Hydrogen coordinator caused more idle workers & 34.1% QA misses | Ultra-tight budget runs only (accept higher rework). |
| **All-Carbon** | 6h 50m (slowest) | ~82–83 | High | **5.4× Hydrogen cost**; lowest QA miss rate (28.2%) | Rare high-assurance cases where latency and spend do not matter. |

---

## 3. Quantified Failure Modes & Verified Fixes

| Failure Mode Observed | Benchmark Impact | Verified Architectural Fix |
| :--- | :--- | :--- |
| **Coordinator assigns every ticket via board** | Only **2.8 of 6.4** workers busy on average; one coordinator stall halted the entire team for **103 minutes**. | Store tasks in GitHub Issues; let workers self-claim via `ready.sh` + atomic `claim.sh`. Coordinator only manages pool lifecycle (~5% of tokens). |
| **LLM-coordinated Git merges** | **47 conflicts in 84 landings** and **405 lines silently lost**. | **0 conflicts** after moving to branch-per-issue + `land.sh` (rebase & full verify outside lock → short `flock` for fast smoke + single push → release). Median lock hold: **7–18s**. |
| **No post-push verification on `main`** | Clean-looking rebase dropped an import and broke production for **58 minutes** while unit tests passed. | Re-run full `make verify` on `main` right after push; auto-file a `P1` `regression` issue if red. Include an outage-derived smoke test inside the lock (stopped 4 broken merges across 1,598 landings). |
| **Swarm stops finding work after seed backlog** | Sat idle for **158 minutes** (dropped to 1–1.6 busy workers; filed only **3** new issues vs **37** with sweeps). | Trigger a `run_workflow` UX/API discovery sweep at most every **80 min** (30 min when idle), capped at **15 new issues/hr**. Unlimited sweeps wasted up to 50% of budget. |
| **Spawning full pool at `t=0`** | Launching **27 workers in hour 1** burned **35% of the 12-hour budget** in the first hour and caused rate-limit storms. | Ramp **<= 12 workers**, add **+6 every 10 min**, cap at **30 total agents** (~20 while a sweep runs). Pause ramp on HTTP 429 spikes. |
| **Long-lived workers accumulating compactions** | Single workers hit **28 compactions** and drifted from `AGENTS.md` rules. | Retire workers after **5 landed issues** (`[retire]`) and spawn fresh replacements. |
| **Approved branch stuck unmerged** | One stalled issue blocked **5–6 downstream tickets for 6–8 hours**. | Coordinator checks every wake-up: if `[reviewed] #N approve` is unmerged after **30 min** (or 2 workers report `blocked by #N`), spawn a fresh worker to land `origin/issue-N`. |
| **Built-in LLM `@monitor` stall checker** | Burned **12% of total tokens** while catching **0 real stalls**. | Skip `@monitor` on long runs; use zero-token external telemetry (`events.jsonl` / `swarm-dash`). |
| **Mocked-only tests for LLM/live API changes** | Prompt rewrite broke Maps grounding **7 of 7 times** while fake-model unit tests stayed green. | Require `>= 3` live runs across varied wordings for prompt/tool/parser edits; reviewer rejects without pass-count evidence. |
| **Self-checks using DOM existence** | Reported *"map present"* for **10 hours** while human/fresh reviewers saw blank maps. | Judge UI from rendered screenshots via an independent agent that did not author the diff. |
| **Shared production environment** | Agents deleted **~590 saved user sessions** and fought over connections for hours. | Always provision an isolated agent deployment and seeded copy of the database. |

---

## 4. Operational Note on Automation & Licensing

Running interactive `/swarm` inside Antigravity works normally on user workspaces, whereas driving `agy` headlessly from external benchmark harnesses or automation scripts requires a Google Cloud pay-as-you-go or Gemini Enterprise billing project rather than consumer plans.

## Attribution

- Kaz Sato, *Agent swarm development with Antigravity, Part 2: a 12-hour benchmark and the agy swarm playbook*, Google Cloud Community (Medium, Dec 2026): https://medium.com/google-cloud/agent-swarm-development-with-antigravity-part-2-a-12-hour-benchmark-and-the-agy-swarm-playbook-178269b7d3c9
- Open-source playbook & `swarm-dash` (Apache-2.0): https://github.com/kazunori279/agy-swarm-playbook
