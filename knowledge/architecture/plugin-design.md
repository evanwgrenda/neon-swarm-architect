# Plugin Architecture & Goal Contracts

## Zero-Duplication Packaging
- Root `plugin.json` exposes the plugin to `agy plugin install` and `~/.gemini/config/plugins/neon-swarm-architect` (symlinked directly to this repo during local development).
- `.agents/skills.json` points to `{"entries": [{"path": "skills"}]}` so workspace and plugin installs share the exact same `skills/swarm-prompt-architect/` files.

## Tier Ladder & Launch Commands
- **Tier G (`/goal`):** Single-agent autonomous goal loop for 1–3 tasks, sequential refactors, or budget-constrained builds.
- **Tier S (`/swarm`):** Parallel read-only audit/investigation (`workspace: "inherit"`, `<=20`-line worker handoffs, cross-module synthesis with Critical/High code patches).
- **Tier M (`/goal /swarm`):** Scoped 4–15 task coding sprint using native `swarm{action:"add"}`, isolated worktrees/branches, dedicated non-coding reviewer (5-point rejection checklist), portable `land-tier-m.sh`, and shared-hub partitioning.
- **Tier L (`/goal /swarm` + `run_workflow`):** Multi-hour backlog team (15–100+ issues) adding externalized GitHub issue state, scripted `ready.sh`/`claim.sh`/`land.sh`, ramp/cap/retire pacing, and rate-limited discovery sweeps.

## Law #11: Goal-Locked Completion
Every generated template enforces:
1. A machine-checkable **`## Goal & Exit Gate`** (verify commands, live checks, clean git state, and a whole-goal post-merge verifier pass).
2. **No-Early-Exit rules** so the coordinator never pauses for mid-run confirmation or declares partial victory.
3. A **Safe Escape Hatch** (hard external blockers or 3 consecutive failed repair cycles on the same root error) so unattended runs never burn infinite quota on impossible specs.
