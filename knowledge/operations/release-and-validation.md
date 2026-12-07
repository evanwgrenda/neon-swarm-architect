# Operations: Validation, Testing & Release

## Script Verification (macOS & Linux)
1. Syntax check both scripts with `bash -n`:
   - `bash -n skills/swarm-prompt-architect/scripts/audit-repo-readiness.sh`
   - `bash -n skills/swarm-prompt-architect/scripts/land-tier-m.sh`
2. Ensure executable bits are committed in git (`chmod +x skills/swarm-prompt-architect/scripts/*.sh`).
3. Smoke-test `audit-repo-readiness.sh` on both a real repo (this repo) and a repo with stub `echo` targets / local backlog / open remote branches.
4. Smoke-test `land-tier-m.sh` end-to-end against a temporary bare local remote: verify clean landing (exit `0`), `events.jsonl` write, and stale-main rejection (exit `42`) when `origin/main` advances.

## Antigravity Plugin Validation Gate
Run before every commit and push:
```bash
node /Users/volpicel/AGY/neon-christmas/scripts/validate-plugin.mjs /Users/volpicel/AGY/drops/neon-swarm-architect
```
Must exit `0` with `0` errors and clean `knowledge/index.yaml` verification.
