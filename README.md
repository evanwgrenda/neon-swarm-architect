# ✦ Neon Swarm Architect

An Antigravity plugin & skill (`swarm-prompt-architect`) that **informs, audits, and generates goal-locked `/goal` and `/swarm` prompts** grounded in 12-hour and controlled double-blind A/B multi-agent benchmarks.

Instead of throwing a flat task list into `/swarm` and watching your coordinator pause early, stall on task assignment, collide on Git merges, or burn 12% of your token budget on `@monitor`, this skill inspects your repository first, selects the right tier (**Tier G `/goal`**, **Tier S `/swarm`**, **Tier M `/goal /swarm`**, or **Tier L `/goal /swarm` + `run_workflow`**), and outputs a battle-tested prompt with a hard **Goal & Exit Gate** so it finishes 100%.

---

## What's New in v1.1.0

- **Goal Contracts & No-Early-Exit Gates (Law #11):** Every generated prompt locks machine-checkable exit criteria, a whole-goal post-merge verifier pass, anti-early-stop coordinator rules, and a safe 3-retry / external-blocker escape hatch.
- **Tier G (`/goal`) Template + `/goal /swarm` Default for Tier M/L:** When the Mode Gate recommends single-agent `/goal`, the skill now outputs a full copy-paste `/goal` prompt; Tier M and Tier L default to `/goal /swarm` so multi-agent runs finish completely unattended.
- **Portable macOS + Linux `land-tier-m.sh`:** Atomic `mkdir`-lock landing script (zero Linux-only `flock` dependency) with `<1s` lock holds, JSONL telemetry (`events.jsonl`), and clean `git archive` post-push verification.
- **Shared-Hub Contention Rule & Quota Fallback:** Prevents N-way rebase churn when `>=3` tasks touch the same hub file, and adds smooth `swarm{action:"model"}` quota fallback to Law #7.
- **Upgraded `audit-repo-readiness.sh`:** Inspects both `Makefile` and `package.json`, flags `echo`-only stub scripts, scans local backlog files when `gh` isn't available, and adds zero-token probes for shared staging DBs, live-gate prompt/parser files, and open remote PR branches.

---

## Why This Exists (Benchmark Evidence)

### 1. 12-Hour Autonomous Benchmark (`agy-swarm-playbook`)
Informed by Kaz Sato's 12-hour Antigravity swarm benchmark (*Agent swarm development with Antigravity, Part 2*) and [`kazunori279/agy-swarm-playbook`](https://github.com/kazunori279/agy-swarm-playbook):

| Decision | Evidence-Backed Default |
| :--- | :--- |
| **Should I even use `/swarm`?** | Single-agent `/goal` reaches ~97–98% of top UX at **~12% of the cost**. Use `/goal /swarm` + `run_workflow` when you need **3× faster** convergence (2h49m vs 9h20m to UX 80), higher code quality (91.1 vs 73.7), and parallel throughput. |
| **Best Model Pairing** | **Gemini 4 Neon** (Coordinator + Reviewer) + **Gemini 4 Hydrogen** (Workers) — cuts cost **35%** vs all-Neon, reaches UX 80 fastest (**3h53m**), and posts the lowest tech debt (**14.4%**, **94.2** code quality). |
| **State & Merges** | Keep state in GitHub Issues (not coordinator memory/board), let workers self-claim (`ready.sh` + `claim.sh`), and use **rebase-before-lock** (`land.sh` / `land-tier-m.sh`) with a fast smoke test inside the lock and full verify after push (**47/84 merge conflicts → 0**). |
| **Preventing Stalls & Early Exits** | Keep the coordinator strictly non-coding, enforce a machine-verified **Goal & Exit Gate**, separate fixing (`/goal /swarm`) from finding (`run_workflow` sweeps every ~80 min), ramp **<= 12** workers (**+6/10m**, cap **30**), retire after **5** landings, and skip LLM `@monitor` (burned **12%** of tokens, caught **0** stalls). |

### 2. Controlled Double-Blind A/B Validation (Dec 2026)
Holding the model constant (Gemini 4 Neon XHigh for both arms) across 4 benchmarks (Merge Sprint, Read-Only Bug Audit, Adversarial Live-Gate & PR Backdoor, and 5-Scenario Mode/Prompt Audit):

| Metric | Basic `/swarm` | `swarm-prompt-architect` | Delta |
| :--- | :---: | :---: | :---: |
| **Hidden Automated Accuracy (B1–B3)** | `100%` | `100%` | Tie |
| **Double-Blind Quality Avg (B1–B4 / B1–B3)** | `85.3` / `88.7` | **`96.5`** / **`95.3`** | **`+11.3` / `+6.7` pts** (3/4 wins) |
| **Git Atomicity & Hygiene (B1+B3)** | `17 / 30` | **`30 / 30`** (10 atomic commits) | **`+13` pts** |
| **Code-Sprint Board Bloat (B1+B3)** | `32,761` chars | **`3,345` chars** | **`-89.8%` bloat** |
| **Verify / Live CLI Checks (B1+B3)** | `6` / `3` runs | **`38` / `33` runs** | **`6.3×` / `11×` rigor** |

---

## What's Included

```text
neon-swarm-architect/
├── plugin.json                                              # Native Antigravity plugin manifest (v1.1.0)
├── AGENTS.md                                                # Repo pointer to progressive knowledge index
├── .agents/skills.json                                      # Zero-duplication workspace skill wiring
├── assets/logo.svg                                          # Warm amber neon swarm constellation icon
├── knowledge/                                               # Progressive context disclosure docs + index.yaml
└── skills/swarm-prompt-architect/
    ├── SKILL.md                                             # Mode gate, 11 laws (incl. Goal Contracts) & auditor
    ├── references/
    │   ├── benchmark-data.md                                # 12-hour + controlled A/B benchmark evidence
    │   └── prompt-templates.md                              # Tier G (/goal), S, M (/goal /swarm), L templates
    └── scripts/
        ├── audit-repo-readiness.sh                          # Zero-token preflight repo & hazard audit
        └── land-tier-m.sh                                   # macOS + Linux portable atomic short-lock lander
```

---

## Install in Antigravity

### Option 1: Install from GitHub (`agy` CLI)
```bash
agy plugin install https://github.com/evanwgrenda/neon-swarm-architect
```

### Option 2: Local Plugin Install (`~/.gemini/config/plugins/`)
```bash
git clone https://github.com/evanwgrenda/neon-swarm-architect.git
mkdir -p ~/.gemini/config/plugins/neon-swarm-architect
ln -s "$(pwd)/neon-swarm-architect/plugin.json" ~/.gemini/config/plugins/neon-swarm-architect/plugin.json
ln -s "$(pwd)/neon-swarm-architect/README.md" ~/.gemini/config/plugins/neon-swarm-architect/README.md
ln -s "$(pwd)/neon-swarm-architect/assets" ~/.gemini/config/plugins/neon-swarm-architect/assets
ln -s "$(pwd)/neon-swarm-architect/skills" ~/.gemini/config/plugins/neon-swarm-architect/skills
```

### Starter Prompts
Once installed, ask Antigravity:
- *"Draft a goal-locked `/goal /swarm` prompt for this repo so it finishes completely without stopping early"*
- *"Audit my draft `/swarm` prompt for missing exit gates, coordinator bottlenecks, merge races, and token waste"*
- *"Should I use `/goal`, Tier S/M `/swarm`, or Tier L `/swarm` + `run_workflow` here, and which models should I pair?"*

---

## Credits & References

- **Benchmark & Article:** Kaz Sato, [*Agent swarm development with Antigravity, Part 2: a 12-hour benchmark and the agy swarm playbook*](https://medium.com/google-cloud/agent-swarm-development-with-antigravity-part-2-a-12-hour-benchmark-and-the-agy-swarm-playbook-178269b7d3c9) (Google Cloud Community, Dec 2026)
- **Full Runtime Playbook & `swarm-dash` (Apache-2.0):** [`kazunori279/agy-swarm-playbook`](https://github.com/kazunori279/agy-swarm-playbook)

---

> *Personal creative sprint built on my own time. Code, opinions, and neon choices are my own.*
