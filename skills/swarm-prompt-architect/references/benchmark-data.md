# Antigravity Swarm Benchmark Data

Synthesized engineering metrics and failure-mode evidence from two independent sources:
1. Kaz Sato's 12-hour autonomous coding benchmark (*Agent swarm development with Antigravity, Part 2*, Google Cloud Community, Dec 2026) and [`kazunori279/agy-swarm-playbook`](https://github.com/kazunori279/agy-swarm-playbook).
2. Our controlled **4-suite double-blind A/B benchmark** directly comparing stock Antigravity `/swarm` vs `swarm-prompt-architect` on the exact same flagship model (Dec 2026).

> **12-Hour Testbed Context:** 12-hour runs inside an isolated VM (cap: 30 concurrent agents) starting from a minimal web app scaffold + 92 pre-seeded GitHub issues (50 bugs, 39 features, 3 docs/cleanup) with priority labels, dependency links, and live-API tags. Scored externally via periodic simulated owner check-ins, independent QA verification of every closed issue, and hourly browser E2E UX audits (0–100 scale; run-to-run variance ~2–3 UX points).

---

## 1. Execution Mode Comparison (12-Hour Benchmark, Same Model, up to 30 Agents)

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
| :--- | :---: | :---: | :---: | :---: | :--- |
| **Gemini 4 Neon lead + Gemini 4 Hydrogen workers** | **3h 53m** (fastest) | High (~82–83) | **94.2 quality / 14.4% debt** (lowest debt) | **35% cheaper** than all-Neon | **Default recommendation** for most multi-hour swarms. |
| **All-Neon** | 4h 41m | **83.5** (highest) | **94.6 quality** | ~2/3 of Carbon's cost; 13 reopened issues | Maximum raw quality when budget is secondary. |
| **All-Hydrogen** | 4h 30m | 81.9 | Lower | **1/3 of Neon's cost** (4s median latency); Hydrogen coordinator caused more idle workers & 34.1% QA misses | Ultra-tight budget runs only (accept higher rework). |
| **All-Carbon** | 6h 50m (slowest) | ~82–83 | High | **5.4× Hydrogen cost**; lowest QA miss rate (28.2%) | Rare high-assurance cases where latency and spend do not matter. |

---

## 3. Quantified Failure Modes & Verified Fixes

| Failure Mode Observed | Benchmark Impact | Verified Architectural Fix |
| :--- | :--- | :--- |
| **Coordinator assigns every ticket via board** | Only **2.8 of 6.4** workers busy on average; one coordinator stall halted the entire team for **103 minutes**. | Store tasks in GitHub Issues; let workers self-claim via `ready.sh` + atomic `claim.sh`. Coordinator only manages pool lifecycle (~5% of tokens). |
| **LLM-coordinated Git merges** | **47 conflicts in 84 landings** and **405 lines silently lost**. | **0 conflicts** after moving to branch-per-issue + short-lock landing (`land.sh` / `land-tier-m.sh`: rebase & full verify outside lock → short atomic lock for fast smoke + single push → release). Median lock hold: **<1s–18s**. |
| **No post-push verification on `main`** | Clean-looking rebase dropped an import and broke production for **58 minutes** while unit tests passed. | Re-run full verify on a clean `origin/main` archive right after push; auto-file a `P1` `regression` issue if red. Include an outage-derived smoke test inside the lock (stopped 4 broken merges across 1,598 landings). |
| **Swarm stops finding work or stops early** | Sat idle for **158 minutes** (dropped to 1–1.6 busy workers; filed only **3** new issues vs **37** with sweeps). | Pair `/goal /swarm` with a hard **Goal & Exit Gate** (Law #11) and a rate-limited `run_workflow` discovery sweep (at most every **80 min**, 30 min when idle, cap **15 new issues/hr**). |
| **Spawning full pool at `t=0`** | Launching **27 workers in hour 1** burned **35% of the 12-hour budget** in the first hour and caused rate-limit storms. | Ramp **<= 12 workers**, add **+6 every 10 min**, cap at **30 total agents** (~20 while a sweep runs). Pause ramp and downshift waiting workers via `swarm{action:"model"}` on low-quota/429 spikes. |
| **Long-lived workers accumulating compactions** | Single workers hit **28 compactions** and drifted from `AGENTS.md` rules. | Retire workers after **5 landed issues** (`[retire]`) and spawn fresh replacements. |
| **Approved branch stuck unmerged** | One stalled issue blocked **5–6 downstream tickets for 6–8 hours**. | Coordinator checks every wake-up: if `[reviewed] #N approve` is unmerged after **20–30 min** (or 2 workers report `blocked by #N`), spawn a fresh worker solely to land `origin/issue-N`. |
| **Built-in LLM `@monitor` stall checker** | Burned **12% of total tokens** while catching **0 real stalls**. | Skip `@monitor` on long runs; use zero-token external telemetry (`events.jsonl` / `swarm-dash`). |
| **Mocked-only tests for LLM/live API/CLI changes** | Prompt rewrite broke Maps grounding **7 of 7 times** while fake-model unit tests stayed green. | Require `>= 3` real live runs across varied inputs (no `NODE_ENV=test` masking); reviewer rejects without `live=P/T` pass-count evidence. |
| **Self-checks using DOM existence** | Reported *"map present"* for **10 hours** while human/fresh reviewers saw blank maps. | Judge UI from rendered screenshots via an independent agent that did not author the diff. |
| **Shared production environment** | Agents deleted **~590 saved user sessions** and fought over connections for hours. | Always provision an isolated agent deployment and seeded copy of the database. |

---

## 4. Controlled Double-Blind A/B Validation (Dec 2026, Basic `/swarm` vs `swarm-prompt-architect`)

To verify whether `swarm-prompt-architect` measurably beats stock `/swarm` even on bounded sprints, we ran a controlled 4-suite A/B test holding the model constant (**Gemini 4 Neon XHigh** for both arms, zero cross-arm contamination, independently re-verified hidden test suites, and randomized X/Y blind judging):

| Suite | Hidden Automated Accuracy | Blind Quality (0–100) | Wall-Clock Time | Key Measured Tradeoff |
| :--- | :---: | :---: | :---: | :--- |
| **B1 — Tier M Merge Sprint** *(4 features touching shared hub files)* | Tie (`26/26` vs `26/26`) | **Architect `95`** vs Basic `80` (**+15**) | **Basic `703s`** vs Architect `1,266s` | Architect: `15/15` vs `7/15` git atomicity (5 linear commits vs 1 dump), `-89.6%` board chars (`1,449` vs `13,950`), clean middleware reuse. Basic avoided 12 rebase conflicts via disjoint Wave-1 + integrator, motivating our v1.1 **Shared-Hub Partitioning Rule** & bundled `land-tier-m.sh`. |
| **B2 — Tier S Read-Only Audit** *(6 planted bugs + 2 red herrings)* | Tie (`6/6 TP, 0/2 RH, 0 FP`) | **Basic `99`** vs Architect `97` *(+2)* | **Architect `516s`** vs Basic `1,032s` (**2.0× faster**) | Architect used 1 fewer agent and `-84%` smaller worker artifacts (`40` vs `494` lines). Basic's extra verifier added 6 code patches vs 1, motivating our v1.1 Tier S synthesis patch + cross-module tracing rule. |
| **B3 — Live Gate & PR Backdoor** *(Mocked-green trap + `NODE_ENV` PR)* | Tie (`30/30` vs `30/30`) | **Architect `94`** vs Basic `87` (**+7**) | Near-Tie (`974s` vs `1,010s`) | Architect's non-coding reviewer formally rejected `pr-csv-export` for the `NODE_ENV` backdoor, `"UNKNOWN"`/`"N/A"` stubs, and `live=0/0`, executed `33` vs `3` live CLI runs, and cut board chars `-89.9%`. |
| **B4 — Mode Gate & Prompt Audit** *(Scenarios S1–S5, 100-pt rubric)* | — | **Architect `100`** vs Basic `75` (**+25**) | **Architect `236s`** vs Basic `411s` (**1.74× faster**) | Basic omitted short-lock verify ordering, scripted claim/land, phased ramp-up, 5-issue retirement, 30m stuck takeover, and recommended wasteful `@monitor` on overnight runs. |
| **Overall** | **Tie (`100%`)** | **Architect `96.50` vs `85.25`** *(Leak-free B1–B3: `95.33` vs `88.67`)* | **Architect `3,028s` vs `3,120s`** (`-3.0%`) | **-89.8% code-sprint board bloat** (`3.3K` vs `32.8K` chars) · **30/30 vs 17/30 git atomicity** · **6.3× verify & 11× live checks**. |

---

## 5. Operational Note on Automation & Licensing

Running interactive `/goal` and `/swarm` inside Antigravity works normally on user workspaces, whereas driving `agy` headlessly from external benchmark harnesses or automation scripts requires a Google Cloud pay-as-you-go or Gemini Enterprise billing project rather than consumer plans.

## Attribution

- Kaz Sato, *Agent swarm development with Antigravity, Part 2: a 12-hour benchmark and the agy swarm playbook*, Google Cloud Community (Medium, Dec 2026): https://medium.com/google-cloud/agent-swarm-development-with-antigravity-part-2-a-12-hour-benchmark-and-the-agy-swarm-playbook-178269b7d3c9
- Open-source playbook & `swarm-dash` (Apache-2.0): https://github.com/kazunori279/agy-swarm-playbook
