#!/usr/bin/env bash
# Zero-token preflight readiness audit for Antigravity /swarm runs.
# Usage: bash audit-repo-readiness.sh [target-repo-dir]

set -euo pipefail

TARGET="${1:-.}"
if [ ! -d "$TARGET" ]; then
  echo "ERROR: directory not found: $TARGET" >&2
  exit 1
fi

cd "$TARGET"
ABS_DIR="$(pwd)"

echo "=== NEON SWARM READINESS AUDIT ==="
echo "Repo: $ABS_DIR"
echo ""

# 1. Git state
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
  DIRTY="$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
  REMOTE="$(git remote get-url origin 2>/dev/null || echo none)"
  echo "[git] branch=$BRANCH dirty_files=$DIRTY origin=$REMOTE"
else
  echo "[git] NOT a git repository (required for workspace:share & branch isolation)"
fi

# 2. Rules & Spec
RULES_FOUND=()
for f in AGENTS.md GEMINI.md rules/AGENTS.md .agents/rules/AGENTS.md; do
  [ -f "$f" ] && RULES_FOUND+=("$f")
done
if [ "${#RULES_FOUND[@]}" -gt 0 ]; then
  echo "[rules] found: ${RULES_FOUND[*]}"
else
  echo "[rules] MISSING AGENTS.md / GEMINI.md (workers need shared project rules & incident guardrails)"
fi

SPEC_FOUND=()
for p in spec SPEC.md docs/spec docs/REQUIREMENTS.md REQUIREMENTS.md; do
  [ -e "$p" ] && SPEC_FOUND+=("$p")
done
if [ "${#SPEC_FOUND[@]}" -gt 0 ]; then
  echo "[spec] found: ${SPEC_FOUND[*]}"
else
  echo "[spec] MISSING spec/ or SPEC.md (workers diverge wherever the spec is silent)"
fi

# 3. Verification targets (fast vs full vs live)
if [ -f Makefile ]; then
  TARGETS="$(grep -E '^[a-zA-Z0-9_.-]+:' Makefile | cut -d: -f1 | grep -E '^(verify|verify-fast|verify-live|test|lint|smoke|check|build|deploy)$' | tr '\n' ' ' || true)"
  echo "[Makefile] matching targets: ${TARGETS:-none}"
elif [ -f package.json ]; then
  if command -v node >/dev/null 2>&1; then
    SCRIPTS="$(node -e 'try{const p=require("./package.json");console.log(Object.keys(p.scripts||{}).join(" "))}catch{}' 2>/dev/null || true)"
    echo "[package.json] scripts: ${SCRIPTS:-none}"
  else
    echo "[package.json] present (node unavailable to inspect scripts)"
  fi
else
  echo "[verify] No Makefile or package.json detected — define explicit full & fast (<60s) check commands"
fi

# 4. Existing swarm mechanics scripts
SWARM_SCRIPTS=()
for s in ready.sh claim.sh land.sh ux_sweep.py; do
  FOUND="$(find . -maxdepth 5 -name "$s" -not -path '*/node_modules/*' -not -path '*/.git/*' 2>/dev/null | head -n 1 || true)"
  [ -n "$FOUND" ] && SWARM_SCRIPTS+=("$FOUND")
done
if [ "${#SWARM_SCRIPTS[@]}" -gt 0 ]; then
  echo "[swarm-scripts] found: ${SWARM_SCRIPTS[*]}"
else
  echo "[swarm-scripts] none (fine for Tier S/M; Tier L long runs need ready.sh, claim.sh, land.sh, and sweep script)"
fi

# 5. Sweep config
if [ -f .agents/swarm/sweep.md ]; then
  echo "[sweep] found .agents/swarm/sweep.md"
else
  echo "[sweep] none (add .agents/swarm/sweep.md for Tier L run_workflow UX/API sweeps)"
fi

# 6. GitHub issue backlog probe (non-fatal)
OPEN_COUNT="unknown"
if command -v gh >/dev/null 2>&1 && git remote get-url origin >/dev/null 2>&1; then
  if ISSUES_JSON="$(gh issue list --state open --limit 100 --json number,labels 2>/dev/null)"; then
    if command -v python3 >/dev/null 2>&1; then
      SUMMARY="$(printf '%s' "$ISSUES_JSON" | python3 -c '
import json, sys
items = json.load(sys.stdin)
total = len(items)
p0 = sum(1 for i in items if any(l["name"].lower()=="p0" for l in i.get("labels",[])))
p1 = sum(1 for i in items if any(l["name"].lower()=="p1" for l in i.get("labels",[])))
p2 = sum(1 for i in items if any(l["name"].lower()=="p2" for l in i.get("labels",[])))
claimed = sum(1 for i in items if any(l["name"].startswith("claimed:") for l in i.get("labels",[])))
print(f"open={total} (P0={p0}, P1={p1}, P2={p2}, claimed={claimed})")
')"
      OPEN_COUNT="$(printf '%s' "$ISSUES_JSON" | python3 -c 'import json,sys; print(len(json.load(sys.stdin)))')"
      echo "[github-issues] $SUMMARY"
    else
      echo "[github-issues] gh reachable (python3 unavailable for summary)"
    fi
  else
    echo "[github-issues] gh issue list skipped (repo not on GitHub or not authenticated)"
  fi
else
  echo "[github-issues] gh unavailable or no origin remote"
fi

# 7. Quick Tier Recommendation
echo ""
echo "=== SUGGESTED MODE ==="
if [ "$OPEN_COUNT" != "unknown" ] && [ "$OPEN_COUNT" -ge 15 ]; then
  echo "Recommended: Tier L (Playbook /swarm + run_workflow) — $OPEN_COUNT open issues detected."
  echo "Models: Gemini 4 Neon (Coordinator + Reviewer) + Gemini 4 Hydrogen (Issue Workers)."
elif [ "$OPEN_COUNT" != "unknown" ] && [ "$OPEN_COUNT" -ge 4 ]; then
  echo "Recommended: Tier M (Scoped /swarm Sprint) or Single-agent /goal if cost-sensitive — $OPEN_COUNT open issues detected."
  echo "Models: Gemini 4 Neon (Coordinator + Reviewer) + Gemini 4 Hydrogen (Workers)."
else
  echo "Recommended: Single-agent /goal for focused builds, or Tier S plain /swarm for quick read-only parallel audits."
fi
