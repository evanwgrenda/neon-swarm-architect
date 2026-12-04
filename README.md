# ✦ Neon Swarm Architect

An Antigravity plugin & skill (`swarm-prompt-architect`) that **informs, audits, and generates high-throughput `/swarm` prompts** grounded in 12-hour multi-agent benchmark data.

Instead of throwing a flat task list into `/swarm` and watching your coordinator stall, workers collide on Git merges, or `@monitor` burn 12% of your token budget catching zero stalls, this skill inspects your repository first and builds a benchmark-calibrated prompt (plus model pairing and pre-flight checklist).

---

## Why This Exists (Key Benchmark Findings)

Informed by Kaz Sato's 12-hour Antigravity swarm benchmark (*Agent swarm development with Antigravity, Part 2*) and the Apache-2.0 [`agy-swarm-playbook`](https://github.com/kazunori279/agy-swarm-playbook):

| Decision | Evidence-Backed Default |
| :--- | :--- |
| **Should I even use `/swarm`?** | Single-agent `/goal` reaches ~97–98% of top UX at **~12% of the cost**. Use `/swarm` + `run_workflow` when you need **3× faster** convergence (2h49m vs 9h20m to UX 80), higher code quality (91.1 vs 73.7), and parallel throughput. |
| **Best Model Pairing** | **Gemini 4 Neon** (Coordinator + Reviewer) + **Gemini 4 Hydrogen** (Workers) — cuts cost **35%** vs all-Neon, reaches UX 80 fastest (**3h53m**), and posts the lowest tech debt (**14.4%**, **94.2** code quality). |
| **State & Merges** | Keep state in GitHub Issues (not coordinator memory/board), let workers self-claim (`ready.sh` + `claim.sh`), and use **rebase-before-lock** (`land.sh`) with a fast smoke test inside the lock and full verify after push (**47/84 merge conflicts → 0**). |
| **Preventing Stalls** | Keep the coordinator strictly non-coding, separate fixing (`/swarm`) from finding (`run_workflow` sweeps every ~80 min), ramp **<= 12** workers (**+6/10m**, cap **30**), retire workers after **5** landings, and take over approved-but-unmerged branches after **30 min**. |
| **Monitoring** | Skip the built-in LLM `@monitor` watchdog on multi-hour runs (burned **12%** of tokens, caught **0** stalls); use zero-token logs/dashboards instead. |

---

## What's Included

```text
neon-swarm-architect/
├── plugin.json                                              # Native Antigravity plugin manifest
├── .agents/skills.json                                      # Zero-duplication workspace skill wiring
├── assets/logo.svg                                          # Warm amber neon swarm constellation icon
└── skills/swarm-prompt-architect/
    ├── SKILL.md                                             # Main decision gate, 10 laws & prompt workflow
    ├── references/
    │   ├── benchmark-data.md                                # Mode/model tables & quantified failure modes
    │   └── prompt-templates.md                              # Tier S, M, and L /swarm prompt templates
    └── scripts/
        └── audit-repo-readiness.sh                          # Zero-token preflight repo readiness audit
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
- *"Draft a `/swarm` prompt for this repository based on our open issues and test suite"*
- *"Audit my draft `/swarm` prompt for coordinator bottlenecks, merge races, and token waste"*
- *"Should I use `/goal`, `/swarm`, or `/swarm` + `run_workflow` here, and which models should I pair?"*

---

## Credits & References

- **Benchmark & Article:** Kaz Sato, [*Agent swarm development with Antigravity, Part 2: a 12-hour benchmark and the agy swarm playbook*](https://medium.com/google-cloud/agent-swarm-development-with-antigravity-part-2-a-12-hour-benchmark-and-the-agy-swarm-playbook-178269b7d3c9) (Google Cloud Community, Dec 2026)
- **Full Runtime Playbook & `swarm-dash` (Apache-2.0):** [`kazunori279/agy-swarm-playbook`](https://github.com/kazunori279/agy-swarm-playbook)

---

> *Personal creative sprint built on my own time. Code, opinions, and neon choices are my own.*
