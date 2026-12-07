# v1.1.0 Design Decisions (Backed by Dec 2026 Double-Blind A/B Benchmark)

## Summary of Controlled A/B Findings
Testing stock `/swarm` (Arm A) vs `swarm-prompt-architect` v1.0 (Arm B) on identical Gemini 4 Neon XHigh models across 4 suites (Merge Sprint, Read-Only Audit, Live-Gate & PR Backdoor, Mode/Prompt Audit):
- **Automated functional accuracy:** Tied `100%` on bounded flagship sprints (`26/26`, `6/6 TP 0 FP`, `30/30`).
- **Double-blind quality:** Arm B won 3/4 benchmarks (`96.50` vs `85.25`; leak-free B1–B3: `95.33` vs `88.67`).
- **Operational wins:** `-89.8%` code-sprint board bloat (`3,345` vs `32,761` chars), `30/30` vs `17/30` git atomicity, `6.3×` verify runs (`38` vs `6`), `11×` live CLI checks (`33` vs `3`).

## Six Empirical Changes Adopted in v1.1.0
1. **Goal Contracts & Tier G (`/goal` + `/goal /swarm`):** Added a real `/goal` template and mandatory `## Goal & Exit Gate` + Safe Escape Hatch across all tiers so prompts finish 100% unattended.
2. **Portable `scripts/land-tier-m.sh`:** Replaced Linux-only `flock` assumption with atomic `mkdir` locking + clean `git archive` post-push verification + `events.jsonl` logging (works natively on macOS and Linux).
3. **Shared-Hub File Partitioning Rule (Tier M):** Bench 1 showed 4 parallel worktrees editing 3 shared hub files triggered 12 rebase conflicts (+9 min latency vs disjoint Wave-1 + integrator). Tier M now directs Wave-0 scaffolding or factory-reusing Wave-2 integration when `>=3` tasks touch the same hub file.
4. **Upgraded `scripts/audit-repo-readiness.sh`:** Checks both `Makefile` and `package.json`, flags `echo`-only stub targets, parses local backlog files when `gh` is unavailable, stops blindly defaulting unknown backlogs to `/goal`, and adds `.env*` shared-DB, prompt/parser live-gate, and open remote PR branch probes.
5. **Tier S Synthesis Upgrade:** Keeps the `<=20`-line investigator cap (2.00× speedup in Bench 2) while requiring cross-module caller tracing and minimal code patches for Critical/High findings in final synthesis.
6. **`swarm{action:"model"}` Quota Fallback & Native Tool Scope:** Added smooth model downshifting on low quota/429s to Law #7 (a practical win observed in Arm A), and clarified that Tier S/M use native `swarm{action:"add"}` while `run_workflow` belongs to Tier L sweeps.
