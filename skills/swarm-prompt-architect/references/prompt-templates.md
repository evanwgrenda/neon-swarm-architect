# `/swarm` Prompt Templates & Brief Patterns

Select the tier that matches task duration and write surface. Replace `<placeholders>` with real repo paths, verify commands, and issue labels discovered by `scripts/audit-repo-readiness.sh`.

---

## Tier S — Quick Parallel Read-Only Swarm (5–20 min)

Use when auditing a spec, investigating a regression from multiple angles, or reviewing a large diff. **No external scripts or write isolation needed.**

```markdown
/swarm <Short Goal: e.g., Audit checkout latency across frontend, API, and DB queries>

Coordinator rules:
- You do NOT inspect files deeply yourself. Spawn <3-5> read-only investigators with `workspace: "inherit"` (use Gemini 4 Hydrogen for investigators if speed/cost matters; keep Coordinator on Gemini 4 Neon).
- Give each worker a strictly non-overlapping scope:
  1. `inv-1`: <Scope 1 + exact directories/files>
  2. `inv-2`: <Scope 2 + exact directories/files>
  3. `inv-3`: <Scope 3 + exact directories/files>
- Every worker returns concrete file:line evidence, measured timings/facts, and ranked root-cause hypotheses in <= 20 lines on the board.
- Do not use `@all` for status checks. Do not spawn `@monitor`.
- Once all workers report, synthesize one unified action plan with file:line citations and kill the workers.
```

---

## Tier M — Scoped Multi-Feature Sprint (30–120 min, 4–15 Tasks)

Use for bounded code sprints without a full GitHub-issue automation harness. Adds `workspace: "share"`, branch isolation, a non-coding reviewer, and rebase-before-merge.

```markdown
/swarm Complete the following scoped sprint on `<repo-path>` cleanly with zero merge conflicts and verified tests.

## Team & Models
- **Coordinator (Gemini 4 Neon):** Orchestrates only. Never writes code, runs tests, or merges. Do NOT spawn `@monitor`.
- **Reviewer (`reviewer`, Gemini 4 Neon, `workspace: "inherit"`):** Non-coding diff reviewer. Never edits files or merges.
- **Workers (`dev-1`..`dev-<N>`, Gemini 4 Hydrogen, `workspace: "share"`):** Start with at most <N <= 6> workers (one per independent task).

## Tasks (One Branch Per Task)
1. `<branch-1>`: <Task 1 + acceptance criteria + owned files>
2. `<branch-2>`: <Task 2 + acceptance criteria + owned files>
3. `<branch-3>`: <Task 3 + acceptance criteria + owned files>
*(List explicit dependencies: e.g., Task 4 is blocked by Task 1.)*

## Mandatory Worker Loop
1. Read `AGENTS.md` and `<spec-path>` first.
2. Branch from fresh `main`: `git fetch origin && git switch -c <branch> origin/main`.
3. Implement with focused unit/integration tests. Run `<full-verify-cmd>`.
   - If the diff changes an LLM prompt, tool schema, or live API parser, also run `<live-verify-cmd>` at least 3 times across varied inputs and record the pass ratio.
4. Push branch and post ONE line: `@reviewer [review] <task-id> <branch>`. Wait—never self-merge.
5. On `@dev-k [reviewed] <task-id> approve`:
   - Rebase onto latest `origin/main` (resolve conflicts by preserving both sides; never blindly checkout `--ours`/`--theirs`), re-run `<fast-verify-cmd>`, merge/push to `main`, then verify `main` stays green with `<full-verify-cmd>`.
   - Post ONE line: `@coordinator [merged] <task-id> <short summary>`.
6. If idle or blocked, post ONE line (`@coordinator [idle]` or `@coordinator blocked by <task-id>`).

## Reviewer Rules
Reject diffs containing: fabricated/fallback data, test-detecting branches in `src/`, missing/weak tests, spec violations, or unverified live-LLM/API prompt changes. Ignore style nitpicks. Reply in one line:
- `@<worker> [reviewed] <task-id> approve`
- `@<worker> [reviewed] <task-id> <file:line> <concrete fix>; ...`

## Coordinator Wake-Up Rules
- Keep board posts terse; never use `@all`.
- Unblock dependent tasks as prerequisites merge.
- If an approved branch is unmerged after 20 minutes, kill the stuck worker and assign a fresh worker solely to land that branch.
- Kill idle workers immediately. When all tasks merge and `<full-verify-cmd>` passes on `main`, summarize results and stop.
```

---

## Tier L — Long-Running Autonomous Dev Team (2–12+ Hours, Backlog-Driven)

Use for large issue backlogs (20–100+ GitHub issues). Follows the full 12-hour benchmark playbook: externalized state, scripted self-claiming & merge lock, thin coordinator, non-coding reviewer, periodic `run_workflow` discovery sweeps, and ramp/cap/retire pacing.

```markdown
/swarm Run an autonomous engineering team over `<owner>/<repo>`'s GitHub issue backlog using the benchmark playbook.

## Architecture Laws
1. **Externalized State:** GitHub Issues are the single source of truth (`P0`/`P1`/`P2`, `owner-request`, `regression`, `ux-found`, `claimed:<worker>`, `Blocked by: #N`, commit footer `Fixes #N`). Board messages are strictly 1-line signals—never paste logs or maintain a task list in coordinator context.
2. **Scripted Mechanics:** Workers self-claim via `<scripts-dir>/ready.sh` + `<scripts-dir>/claim.sh` and land via `<scripts-dir>/land.sh` (rebase & full `<full-verify-cmd>` outside lock → short `flock` for `<fast-verify-cmd>` + single push → release → post-push `<full-verify-cmd>` on `main`).
3. **Thin Coordinator (Gemini 4 Neon):** You do ZERO coding, testing, or merging. Never use `@all`. Never spawn the built-in LLM `@monitor` watchdog (rely on zero-token event logs / `swarm-dash`).
4. **Separate Fixing from Finding:** The swarm clears issues; a rate-limited `run_workflow` sweep (`<sweep-script>`) tests the isolated staging environment (`<staging-url-or-cmd>`) at most every **80 minutes** (30 min when queue is empty; cap 15 new issues/hr) using fresh eyes (screenshots/real journeys) and files new GitHub issues.

## Model Pairing & Pool Pacing
- **Coordinator & Reviewer(s):** Gemini 4 Neon (`reviewer` uses `workspace: "inherit"`; add `reviewer-2` when > 10 workers are active).
- **Issue Workers (`dev-1`, `dev-2`, ...):** Gemini 4 Hydrogen (`workspace: "share"`). Never reuse killed names—keep incrementing.
- **Ramp-Up:** Start with at most **12** issue workers (pre-claim each worker's first issue with `claim.sh <N> dev-<k>` before adding it). Add at most **+6 workers every 10 minutes** while ready issues exist and HTTP 429 / quota errors stay low.
- **Ceiling:** At most **30 total live agents** (keep swarm <= **20** while a `run_workflow` sweep is active).
- **Retirement:** Retire any worker after **5 landed issues** (`[retire]`) to prevent compaction drift; kill it and spawn a fresh replacement if ready work remains.

## Priority Order
`owner-request` → `regression` → `P0` → `P1` (including P1 `ux-found`) → `P2` backlog → `P2` `ux-found`. Always respect `Blocked by: #N`.

## Coordinator Wake-Up Checklist (Run, Then End Turn)
1. **Fill Pool:** Run `ready.sh`. Spawn workers (respecting ramp-up & cap) for unclaimed ready issues, pre-claiming each initial issue.
2. **Retire / Trim:** On `[idle]` or `[retire]`, kill the worker, strip any unmerged `claimed:<worker>` label, and replace if work waits.
3. **Unstick Blockers:** If any `[reviewed] #N approve` is unmerged after **30 minutes**, or >= 2 workers report `blocked by #N`, kill the stuck worker, remove its `claimed:` label, and spawn a fresh worker solely to land `origin/issue-N` (not re-implement it).
4. **Scale Review:** Maintain 1 reviewer; add `reviewer-2` while > 10 workers are active.
5. **Sweep Cadence:** Launch `run_workflow` sweep when due (script enforces 80m / 30m cooldown). Spawn workers for newly filed issues when it finishes.
6. **End Turn:** Wait reactively for the next board signal or workflow completion.
```

---

## One-Line Board Signal Protocol

Enforce this terse format across every Tier M / Tier L worker and reviewer brief to prevent board bloat and compaction loss:

| Direction | Exact One-Line Format | Meaning |
| :--- | :--- | :--- |
| Worker → Reviewer | `@reviewer [review] #<N> issue-<N>` | Branch pushed, full verify green, ready for diff review |
| Reviewer → Worker | `@dev-<k> [reviewed] #<N> approve` | Approved to acquire merge lock via `land.sh` |
| Reviewer → Worker | `@dev-<k> [reviewed] #<N> <file:line> <fix>; ...` | Concrete blocking defects to fix before re-review |
| Worker → Coordinator | `@coordinator [merged] #<N> <one-line summary>` | Landed on `main`, post-push check & deploy verified |
| Worker → Coordinator | `@coordinator blocked by #<M>` | Unmet dependency; worker moves to another ready issue |
| Worker → Coordinator | `@coordinator [idle]` | `ready.sh` returned no claimable issues; ready to kill |
| Worker → Coordinator | `@coordinator [retire]` | Worker hit 5 landed issues; retire and replace cleanly |

---

## Mandatory Reviewer Rejection Checklist

Include these 5 concrete rejection criteria in every Tier M / Tier L reviewer brief (skip style/naming bikeshedding):

1. **Fabricated / fallback data:** Hardcoded coordinates, default metrics, static lists, or keyword-matched stubs pretending to come from a real service.
2. **Mismatched labels/units/locales:** UI or API labels disagreeing with the requested mode, units, place, or language.
3. **Test-detecting production code:** Any `src/` branch checking for mocks, fake runners, or test env flags to alter behavior.
4. **Missing or non-exercising tests:** Code changes without a test that fails if the change is reverted.
5. **Unverified live-model/API edits:** Changes to prompts, tool descriptions, or tool-argument parsing lacking `>= 3` real-service runs across varied wordings posted on the issue.
