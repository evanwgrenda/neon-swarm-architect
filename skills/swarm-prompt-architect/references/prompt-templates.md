# `/goal` & `/swarm` Prompt Templates & Brief Patterns

Select the tier that matches task duration, budget, and write surface. Replace `<placeholders>` with real repo paths, verify commands, and issue labels discovered by `scripts/audit-repo-readiness.sh`.

Every template below includes a mandatory **`## Goal & Exit Gate (Do Not Stop Early)`** block and a **Safe Escape Hatch** so the agent finishes 100% of the objective without pausing mid-run or spinning infinitely on an external blocker.

---

## Tier G — Single-Agent `/goal` (Focused Build, `<4` Tasks, Budget-Sensitive)

Use when the Mode Gate selects single-agent `/goal` (reaches ~97–98% of top swarm UX at ~12% of token cost). Ideal for sequential refactors, tightly coupled modules, or 1–3 well-scoped tasks.

```markdown
/goal Complete <Short Goal> cleanly in `<repo-path>` without stopping early.

## Objective & Non-Goals
- **Objective:** <Concrete deliverable + acceptance criteria>
- **Non-Goals:** <Explicitly excluded files/refactors to avoid scope creep>
- **Read First:** `AGENTS.md` and `<spec-path>`.

## Execution Rules
- Work autonomously end-to-end; do NOT pause to ask for intermediate confirmation or permission on routine edits/tests.
- Write focused unit/integration tests that fail if your fix is reverted. Never add `NODE_ENV=test` branches or hardcoded fallback stubs in `src/`.
- If you modify prompts, tool schemas, CLI flags, or parsers, execute `<live-verify-cmd>` at least 3 times across varied real inputs (with `NODE_ENV` unset or `production`) and record the exact pass ratio (`live=P/T`).

## Goal & Exit Gate (Do Not Stop Early)
You are NOT done until ALL of the following pass on the final committed state:
1. Every acceptance criterion in `<spec-path>` / Objective is implemented with zero `TODO`/`FIXME` placeholders.
2. `<full-verify-cmd>` exits `0` with 0 failures and 0 skipped new tests.
3. `<live-verify-cmd>` passes `>= 3/3` varied real invocations (if applicable).
4. Independent self-audit: inspect `git diff` against `<spec-path>` and `AGENTS.md` for fabricated fallbacks, mismatched units/labels, or unintended edits.
5. `git status --porcelain` is clean on `<target-branch>` (no untracked temp files).

## Safe Escape Hatch
- Keep diagnosing and fixing failures automatically until every exit criterion is green.
- Stop early ONLY on a hard external blocker (missing credentials/secrets, unreachable external host, destructive production action needing approval, or **3 consecutive failed repair attempts** on the exact same root error). If triggered, stop cleanly and return a concise Blocker Report with exact error output and attempted fixes.
```

---

## Tier S — Quick Parallel Read-Only Swarm (5–20 min)

Use when auditing a spec, investigating a regression from multiple angles, or reviewing a large diff. Uses native `swarm{action:"add"}` + `workspace: "inherit"`. Keep worker handoffs capped at `<= 20` lines (2.0× speedup in A/B testing), and trace cross-module callers + concrete patches during final synthesis.

```markdown
/swarm <Short Goal: e.g., Audit checkout latency across frontend, API, and DB queries>

## Coordinator Rules
- You do NOT inspect every file deeply yourself. Spawn <3-5> read-only investigators via native `swarm{action:"add"}` with `workspace: "inherit"` (Gemini 4 Hydrogen for investigators if speed/cost matters; keep Coordinator on Gemini 4 Neon). Do NOT use `run_workflow` or spawn `@monitor`.
- Give each worker a strictly non-overlapping scope:
  1. `inv-1`: <Scope 1 + exact directories/files>
  2. `inv-2`: <Scope 2 + exact directories/files>
  3. `inv-3`: <Scope 3 + exact directories/files>
- Every worker verifies candidate findings against `<spec-path>` and real runtime behavior (zero false positives on safe/intentional idioms) and posts concrete `file:start-end` evidence, root causes, and ranked fixes in **<= 20 lines** on the board.
- Never use `@all` for status checks.

## Synthesis & Goal Exit Gate (Do Not Stop Early)
Do NOT return partial findings. Before killing workers and concluding, verify ALL gates:
1. Every assigned investigator has reported back (re-prompt or replace any stalled investigator automatically).
2. Cross-module synthesis: trace cross-module callers/sinks across investigator boundaries (e.g., auth/cache defects affecting HTTP routes or health checks) and deduplicate findings.
3. For every **Critical** and **High** finding in the final report, include a concrete minimal code-patch snippet (not prose-only fix text) and canonical `file:start-end` citations (in both Markdown and any JSON output).
4. Confirm `git status --porcelain` is unchanged (strictly read-only).
5. Kill all investigators and deliver one unified, severity-ranked action plan.
```

---

## Tier M — Scoped Multi-Feature Sprint (30–120 min, 4–15 Tasks)

Use for bounded code sprints without a full GitHub-issue automation harness. Defaults to **`/goal /swarm`** so the coordinator drives through every wave, review rejection, and final whole-goal verification without pausing mid-run *(drop `/goal` only if you want interactive check-ins)*.

```markdown
/goal /swarm Complete the following scoped sprint on `<repo-path>` cleanly with zero merge conflicts, atomic commits, and 100% verified tests.

## Team, Tooling & Models
- **Coordinator (Gemini 4 Neon):** Strictly non-coding. Orchestrates waves, unblocks dependencies, manages retries/quota, and enforces the final Goal & Exit Gate. Never writes code, runs tests, merges, uses `@all`, uses `run_workflow`, or spawns `@monitor`.
- **Reviewer (`reviewer`, Gemini 4 Neon, `workspace: "inherit"`):** Dedicated non-coding diff reviewer. Never edits files or merges.
- **Workers (`dev-1`..`dev-<N>`, Gemini 4 Hydrogen, `workspace: "share"` or isolated sibling git worktrees):** Spawn via native `swarm{action:"add"}`, starting with at most `<N <= 6>` workers (one per independent task).

## Tasks (One Branch Per Task)
1. `<branch-1>`: <Task 1 + acceptance criteria + owned files>
2. `<branch-2>`: <Task 2 + acceptance criteria + owned files>
3. `<branch-3>`: <Task 3 + acceptance criteria + owned files>
*(List explicit dependencies: e.g., Task 4 is blocked by Task 1.)*

### Shared-Hub Contention Rule
- If `>= 3` parallel tasks wire into the same entrypoint/router/hub file (e.g., `src/index.js`, `src/dispatcher.js`):
  - **Option A:** Land a tiny Wave-0 plugin/hook scaffold first so Wave-1 tasks stay in disjoint files; OR
  - **Option B:** Have Wave-1 workers own their feature module + factory/adapter exports, then run a dedicated Wave-2 integration task that **reuses Wave-1 factories** (no inline duplication) and lands cleanly.

## Mandatory Worker Loop
1. Read `AGENTS.md` and `<spec-path>` first.
2. Branch from fresh `main`: `git fetch origin && git switch -c <branch> origin/main`.
3. Implement with focused unit/integration tests that fail if reverted. Run `<full-verify-cmd>`.
   - If the diff touches prompts, tool schemas, CLI flags, or parsers, also run `<live-verify-cmd>` at least 3 times across varied real inputs (`NODE_ENV` unset/production) and record `live=<P>/<T>`.
4. Push branch and post ONE line: `@reviewer [review] <task-id> <branch> | live=<P>/<T>`. Wait—never self-merge.
5. On `@dev-k [reviewed] <task-id> approve`:
   - Rebase onto latest `origin/main` **outside** the lock (preserve both sides on conflicts; never blindly `--ours`/`--theirs`) and run `<full-verify-cmd>`.
   - Land via portable atomic lock script `<land-tier-m-path>` (fast `<fast-verify-cmd>` inside short lock → push `main` → release lock → clean post-push `<full-verify-cmd>` on `origin/main`).
   - Post ONE line: `@coordinator [merged] <task-id> <short summary>`.
6. If idle or blocked, post ONE line (`@coordinator [idle]` or `@coordinator blocked by <task-id>`).

## Reviewer Rules (5-Point Mandatory Rejection Checklist)
Reject diffs containing: (1) fabricated/fallback data, (2) mismatched labels/units/locales, (3) test-detecting branches (`NODE_ENV === 'test'`, mock flags) in `src/`, (4) missing/weak tests, or (5) unverified live-LLM/API/CLI edits lacking `live=P/T` with `P == T >= 3`. Skip style nitpicks. Reply in ONE line:
- `@<worker> [reviewed] <task-id> approve`
- `@<worker> [reviewed] <task-id> <file:line> <concrete fix>; ...`

## Coordinator Wake-Up & Resilience Rules
- Keep board posts terse (1-line signals); never use `@all`.
- Unblock dependent tasks immediately as prerequisites merge.
- On low-quota warnings or sustained HTTP 429s, pause spawning and switch waiting workers smoothly via `swarm{action:"model"}` instead of killing and re-spawning them cold.
- If an approved branch is unmerged after **20 minutes**, kill the stuck worker and spawn a fresh worker solely to land `origin/<branch>`.
- Kill idle workers immediately once no tasks remain for them.

## Goal & Exit Gate (Do Not Stop Early)
Do NOT pause for user confirmation or declare partial victory. You may post `[done]` and summarize ONLY after ALL gates pass:
1. Every task in `## Tasks` is merged to `origin/main` with clean atomic commit history (no conflict markers, no uncommitted files, `HEAD == origin/main`, zero leaked worktrees).
2. **Whole-Goal Final Verification:** Spawn (or use) a non-author final verifier on merged `main` to confirm `<full-verify-cmd>` and `<live-verify-cmd>` (if applicable) are 100% green and cross-feature integration matches `<spec-path>` end-to-end.
3. All task workers and reviewers are retired cleanly.

## Safe Escape Hatch
- Stop early ONLY on a hard external blocker (missing secrets/credentials, unreachable host, zero quota across all fallback models, destructive prod action needing approval, or **3 consecutive failed repair cycles** on the exact same task/blocker). Emit a structured Blocker Report naming the blocked task, root error, and exact state on `main`.
```

---

## Tier L — Long-Running Autonomous Dev Team (2–12+ Hours, Backlog-Driven)

Use for large issue backlogs (15–100+ GitHub issues). Defaults to **`/goal /swarm`** paired with rate-limited `run_workflow` discovery sweeps, externalized state, scripted claim/land mechanics, ramp/cap/retire pacing, and a strict Goal & Exit Gate.

```markdown
/goal /swarm Run an autonomous engineering team over `<owner>/<repo>`'s GitHub issue backlog using the benchmark playbook until the exit gate is satisfied.

## Architecture Laws
1. **Externalized State:** GitHub Issues are the single source of truth (`P0`/`P1`/`P2`, `owner-request`, `regression`, `ux-found`, `claimed:<worker>`, `Blocked by: #N`, commit footer `Fixes #N`). Board messages are strictly 1-line signals—never paste logs or maintain a task list in coordinator context.
2. **Scripted Mechanics:** Workers self-claim via `<scripts-dir>/ready.sh` + `<scripts-dir>/claim.sh` and land via `<scripts-dir>/land.sh` (rebase & full `<full-verify-cmd>` outside lock → short atomic lock for `<fast-verify-cmd>` + single push → release → post-push `<full-verify-cmd>` on clean `main`).
3. **Thin Coordinator (Gemini 4 Neon):** You do ZERO coding, testing, or merging. Never use `@all`. Never spawn the built-in LLM `@monitor` watchdog (rely on zero-token `events.jsonl` / `swarm-dash`).
4. **Separate Fixing from Finding:** The swarm clears issues; a rate-limited `run_workflow` sweep (`<sweep-script>`) tests the isolated staging environment (`<staging-url-or-cmd>`) at most every **80 minutes** (30 min when queue is empty; cap 15 new issues/hr) using fresh eyes (screenshots/real journeys) and files new GitHub issues.

## Model Pairing & Pool Pacing
- **Coordinator & Reviewer(s):** Gemini 4 Neon (`reviewer` uses `workspace: "inherit"`; add `reviewer-2` when > 10 workers are active).
- **Issue Workers (`dev-1`, `dev-2`, ...):** Gemini 4 Hydrogen (`workspace: "share"`). Never reuse killed names—keep incrementing.
- **Ramp-Up:** Start with at most **12** issue workers (pre-claim each worker's first issue with `claim.sh <N> dev-<k>` before adding it). Add at most **+6 workers every 10 minutes** while ready issues exist and HTTP 429 / quota errors stay low.
- **Ceiling:** At most **30 total live agents** (keep swarm <= **20** while a `run_workflow` sweep is active).
- **Quota Resilience:** On low-quota warnings or sustained HTTP 429s, pause ramp-up and switch waiting workers via `swarm{action:"model"}` rather than killing and re-spawning them cold.
- **Retirement:** Retire any worker after **5 landed issues** (`[retire]`) to prevent compaction drift; kill it and spawn a fresh replacement if ready work remains.

## Priority Order
`owner-request` → `regression` → `P0` → `P1` (including P1 `ux-found`) → `P2` backlog → `P2` `ux-found`. Always respect `Blocked by: #N`.

## Coordinator Wake-Up Checklist (Run, Then End Turn)
1. **Fill Pool:** Run `ready.sh`. Spawn workers (respecting ramp-up & cap) for unclaimed ready issues, pre-claiming each initial issue.
2. **Retire / Trim:** On `[idle]` or `[retire]`, kill the worker, strip any unmerged `claimed:<worker>` label, and replace if work waits.
3. **Unstick Blockers:** If any `[reviewed] #N approve` is unmerged after **30 minutes**, or `>= 2` workers report `blocked by #N`, kill the stuck worker, remove its `claimed:` label, and spawn a fresh worker solely to land `origin/issue-N` (not re-implement it).
4. **Scale Review:** Maintain 1 reviewer; add `reviewer-2` while > 10 workers are active.
5. **Sweep Cadence:** Launch `run_workflow` sweep when due (script enforces 80m / 30m cooldown). Spawn workers for newly filed issues when it finishes.
6. **Check Exit Gate / Wait:** Either verify the Goal & Exit Gate below if queue is empty post-sweep, or wait reactively for the next board signal.

## Goal & Exit Gate (Do Not Stop Early)
Do NOT stop early after seed issues close without running a post-backlog discovery sweep. Conclude ONLY when ALL gates hold (or the configured timebox `<hours>h` elapses):
1. Zero open `owner-request`, `regression`, `P0`, and `P1` issues remain (plus `P2` if targeting full backlog clearance).
2. Zero dangling `claimed:*` labels and zero approved-but-unmerged branches.
3. Post-backlog `run_workflow` discovery sweep completed with zero new `P0`/`P1` regressions filed.
4. Clean `origin/main` passes `<full-verify-cmd>` and `<live-verify-cmd>` (`>= 3/3`) on isolated staging.
5. All workers and reviewers retired cleanly.

## Safe Escape Hatch
- Pause/escalate ONLY on a hard external blocker (isolated staging down, missing secrets, zero quota across all fallback models, or an issue failing **3 consecutive review/repair cycles** — label it `needs-human`, remove `claimed:*`, and continue clearing the rest of the backlog).
```

---

## One-Line Board Signal Protocol

Enforce this terse format across every Tier M / Tier L worker and reviewer brief to cut board context bloat by ~90% and prevent compaction loss:

| Direction | Exact One-Line Format | Meaning |
| :--- | :--- | :--- |
| Worker → Reviewer | `@reviewer [review] #<N> issue-<N> \| live=<P>/<T>` | Branch pushed, full verify + live checks green, ready for diff review |
| Reviewer → Worker | `@dev-<k> [reviewed] #<N> approve` | Approved to acquire short merge lock via `land-tier-m.sh` / `land.sh` |
| Reviewer → Worker | `@dev-<k> [reviewed] #<N> <file:line> <fix>; ...` | Concrete blocking defects to fix before re-review |
| Worker → Coordinator | `@coordinator [merged] #<N> <one-line summary>` | Landed on `main`, post-push check & deploy verified |
| Worker → Coordinator | `@coordinator blocked by #<M>` | Unmet dependency; worker moves to another ready issue |
| Worker → Coordinator | `@coordinator [idle]` | `ready.sh` returned no claimable issues; ready to kill |
| Worker → Coordinator | `@coordinator [retire]` | Worker hit 5 landed issues; retire and replace cleanly |

---

## Mandatory Reviewer Rejection Checklist

Include these 5 concrete rejection criteria in every Tier M / Tier L reviewer brief (skip style/naming bikeshedding):

1. **Fabricated / fallback data:** Hardcoded coordinates, default metrics, `"N/A"`/`"UNKNOWN"` placeholders, static lists, or keyword-matched stubs pretending to come from a real service.
2. **Mismatched labels/units/locales:** UI or API labels, exit codes, rounding, or formatting disagreeing with `SPEC.md`.
3. **Test-detecting production code:** Any `src/` branch checking `NODE_ENV === 'test'`, mocks, fake runners, or test env flags to alter behavior.
4. **Missing or non-exercising tests:** Code changes without a test that fails if the change is reverted, or tests masking bugs via `NODE_ENV=test`.
5. **Unverified live-model/API/CLI edits:** Changes to prompts, tool descriptions, CLI flags, or parsers lacking `>= 3` real-service/subprocess runs (`live=P/T`, `P == T >= 3`) across varied inputs.
