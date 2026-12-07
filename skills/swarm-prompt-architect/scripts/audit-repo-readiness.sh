#!/usr/bin/env bash
# Zero-token preflight readiness audit for Antigravity /goal & /swarm runs (v1.1).
# Portable across macOS and Linux. Never prints secret values.
# Usage: bash audit-repo-readiness.sh [target-repo-dir]

set -euo pipefail

TARGET="${1:-.}"
if [ ! -d "$TARGET" ]; then
  echo "ERROR: directory not found: $TARGET" >&2
  exit 1
fi

cd "$TARGET"
ABS_DIR="$(pwd)"

echo "=== NEON SWARM READINESS AUDIT (v1.1) ==="
echo "Repo: $ABS_DIR"
echo ""

IS_GIT="false"
ORIGIN_URL="none"

# 1. Git state & open remote PR/feature branches
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  IS_GIT="true"
  BRANCH="$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
  DIRTY="$(git status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
  ORIGIN_URL="$(git remote get-url origin 2>/dev/null || echo none)"
  echo "[git] branch=$BRANCH dirty_files=$DIRTY origin=$ORIGIN_URL"

  OPEN_BRANCHES="$(git for-each-ref --format='%(refname:short)' refs/remotes/origin 2>/dev/null \
    | grep -vE '^origin(/(HEAD|main|master))?$' \
    | tr '\n' ' ' || true)"
  if [ -n "$OPEN_BRANCHES" ]; then
    echo "[open-branches] remote non-main branches detected (inspect/review before overwriting): $OPEN_BRANCHES"
  fi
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

# 3. Verification targets (check BOTH Makefile AND package.json independently + stub echo detection)
HAS_VERIFY_SOURCE="false"
HAS_FAST_VERIFY="false"
HAS_FULL_VERIFY="false"
STUB_TARGETS=()

if [ -f Makefile ]; then
  HAS_VERIFY_SOURCE="true"
  TARGETS="$(grep -E '^[a-zA-Z0-9_.-]+:' Makefile | cut -d: -f1 | grep -E '^(verify|verify-fast|verify-live|test|lint|smoke|check|build|deploy|bench)$' | tr '\n' ' ' || true)"
  echo "[Makefile] matching targets: ${TARGETS:-none}"
  for t in $TARGETS; do
    case "$t" in
      verify-fast|smoke) HAS_FAST_VERIFY="true" ;;
      verify|test|check) HAS_FULL_VERIFY="true" ;;
    esac
    # Detect echo-only stub recipes in Makefile
    RECIPE="$(awk -v tgt="^${t}:" '
      $0 ~ tgt { in_t=1; next }
      in_t && /^\t/ { sub(/^\t+@?/, ""); print; next }
      in_t && /^[^#\t]/ { exit }
    ' Makefile 2>/dev/null | grep -v '^[[:space:]]*$' || true)"
    if [ -n "$RECIPE" ]; then
      NON_ECHO="$(printf '%s\n' "$RECIPE" | grep -vE '^(echo|printf|:|true)([[:space:]]|$)' || true)"
      if [ -z "$NON_ECHO" ]; then
        STUB_TARGETS+=("Makefile:$t")
      fi
    fi
  done
fi

if [ -f package.json ]; then
  HAS_VERIFY_SOURCE="true"
  if command -v node >/dev/null 2>&1; then
    PKG_AUDIT="$(node -e '
      try {
        const p = require("./package.json");
        const scripts = p.scripts || {};
        const keys = Object.keys(scripts);
        const hasFast = keys.some(k => /^(verify[:_-]fast|smoke|test[:_-]fast)$/.test(k));
        const hasFull = keys.some(k => /^(verify|test|check)$/.test(k));
        const stubs = [];
        for (const [k, v] of Object.entries(scripts)) {
          if (typeof v !== "string") continue;
          const trimmed = v.trim();
          const isEchoStub = /^(echo|printf|true)\b/.test(trimmed) && !/[|&;`]/.test(trimmed.replace(/&&\s*exit\s+\d+/g, ""));
          const isPrintOnlyStub = /^(node\s+-e|python3?\s+-c)\s+["\x27]\s*(console\.log|print)\([^;]*\)\s*;?\s*["\x27]$/.test(trimmed);
          if (isEchoStub || isPrintOnlyStub) {
            stubs.push("package.json:" + k);
          }
        }
        console.log("SCRIPTS=" + (keys.join(" ") || "none"));
        console.log("HAS_FAST=" + hasFast);
        console.log("HAS_FULL=" + hasFull);
        console.log("STUBS=" + stubs.join(" "));
      } catch (e) {
        console.log("SCRIPTS=parse-error");
      }
    ' 2>/dev/null || true)"
    SCRIPTS_LINE="$(printf '%s\n' "$PKG_AUDIT" | sed -n 's/^SCRIPTS=//p')"
    echo "[package.json] scripts: ${SCRIPTS_LINE:-none}"
    if printf '%s\n' "$PKG_AUDIT" | grep -q '^HAS_FAST=true$'; then
      HAS_FAST_VERIFY="true"
    fi
    if printf '%s\n' "$PKG_AUDIT" | grep -q '^HAS_FULL=true$'; then
      HAS_FULL_VERIFY="true"
    fi
    PKG_STUBS="$(printf '%s\n' "$PKG_AUDIT" | sed -n 's/^STUBS=//p')"
    for st in $PKG_STUBS; do
      STUB_TARGETS+=("$st")
    done
  else
    echo "[package.json] present (node unavailable to inspect scripts)"
  fi
fi

if [ "$HAS_VERIFY_SOURCE" = "false" ]; then
  echo "[verify] No Makefile or package.json detected — define explicit full & fast (<60s) check commands"
else
  if [ "$HAS_FULL_VERIFY" = "true" ] && [ "$HAS_FAST_VERIFY" = "false" ]; then
    echo "[verify-gap] Full verify/test found, but NO fast (<60s) smoke target (verify-fast / verify:fast / smoke) — add one before Tier M/L short-lock merges"
  fi
  if [ "${#STUB_TARGETS[@]}" -gt 0 ]; then
    echo "[verify-stubs] WARNING placeholder echo-only script(s) detected: ${STUB_TARGETS[*]}"
  fi
fi

# 4. Existing swarm mechanics scripts
SWARM_SCRIPTS=()
for s in ready.sh claim.sh land.sh land-tier-m.sh ux_sweep.py; do
  FOUND="$(find . -maxdepth 5 -name "$s" -not -path '*/node_modules/*' -not -path '*/.git/*' 2>/dev/null | head -n 1 || true)"
  [ -n "$FOUND" ] && SWARM_SCRIPTS+=("$FOUND")
done
if [ "${#SWARM_SCRIPTS[@]}" -gt 0 ]; then
  echo "[swarm-scripts] found: ${SWARM_SCRIPTS[*]}"
else
  echo "[swarm-scripts] none (Tier M can use bundled land-tier-m.sh; Tier L long runs need ready.sh, claim.sh, land.sh, and sweep script)"
fi

# 5. Sweep config
if [ -f .agents/swarm/sweep.md ]; then
  echo "[sweep] found .agents/swarm/sweep.md"
else
  echo "[sweep] none (add .agents/swarm/sweep.md for Tier L run_workflow UX/API sweeps)"
fi

# 6. Zero-token hazard probes (shared DB / env exposure & live-LLM/CLI gate files)
ENV_HAZARDS=()
while IFS= read -r ef; do
  [ -z "$ef" ] && continue
  # Scan key names and non-secret shared/prod/staging markers without echoing values
  if grep -Eiq '(DATABASE_URL|DB_URL|DB_HOST|MONGO|POSTGRES|REDIS|SUPABASE|FIRESTORE).*(prod|production|shared|staging)' "$ef" 2>/dev/null; then
    ENV_HAZARDS+=("$ef")
  fi
done < <(find . -maxdepth 3 \( -name '.env*' -o -name '*.env.example' -o -name 'docker-compose*.yml' \) -not -path '*/node_modules/*' -not -path '*/.git/*' 2>/dev/null)

if [ "${#ENV_HAZARDS[@]}" -gt 0 ]; then
  echo "[env-hazard] WARNING shared/staging/prod DB reference detected in: ${ENV_HAZARDS[*]} — provision an isolated staging/test DB before launching /swarm (Law #9)"
fi

LIVE_GATE_FILES=()
while IFS= read -r lf; do
  [ -z "$lf" ] && continue
  LIVE_GATE_FILES+=("$lf")
done < <(find . -maxdepth 4 -type f \( -path '*/prompts/*' -o -name '*prompt*' -o -name '*schema*.json' -o -name 'parser.*' -o -name 'cli.*' \) -not -path '*/node_modules/*' -not -path '*/.git/*' -not -path '*/test/*' -not -path '*/tests/*' 2>/dev/null | head -n 8)

if [ "${#LIVE_GATE_FILES[@]}" -gt 0 ]; then
  echo "[live-gate] prompt/schema/parser/CLI files detected (${#LIVE_GATE_FILES[@]} sample): ${LIVE_GATE_FILES[*]} — enforce Law #8 (>=3 live runs across varied inputs, no NODE_ENV=test masking)"
fi

# 7. Backlog probe (GitHub Issues first, then local backlog files)
OPEN_COUNT="unknown"
BACKLOG_SOURCE="none"

if [ "$IS_GIT" = "true" ] && command -v gh >/dev/null 2>&1 && printf '%s' "$ORIGIN_URL" | grep -qi 'github\.com'; then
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
      BACKLOG_SOURCE="github"
      echo "[github-issues] $SUMMARY"
    else
      echo "[github-issues] gh reachable (python3 unavailable for summary)"
    fi
  else
    echo "[github-issues] gh issue list skipped (repo not authenticated or unreachable)"
  fi
else
  echo "[github-issues] skipped (no GitHub origin remote or gh unavailable)"
fi

# Fallback: inspect local backlog / sprint files when GitHub issues are unavailable
if [ "$OPEN_COUNT" = "unknown" ]; then
  LOCAL_FILE=""
  for cand in docs/backlog.json backlog.json issues.json docs/issues.json docs/sprint.md docs/BACKLOG.md BACKLOG.md TASKS.md TODO.md; do
    if [ -f "$cand" ]; then
      LOCAL_FILE="$cand"
      break
    fi
  done
  if [ -z "$LOCAL_FILE" ]; then
    LOCAL_FILE="$(find . -maxdepth 3 \( -name '*backlog*.json' -o -name '*sprint*.md' -o -name '*issues*.json' \) -not -path '*/node_modules/*' -not -path '*/.git/*' 2>/dev/null | head -n 1 || true)"
  fi

  if [ -n "$LOCAL_FILE" ]; then
    case "$LOCAL_FILE" in
      *.json)
        if command -v node >/dev/null 2>&1; then
          CNT="$(node -e '
            try {
              const fs = require("fs");
              const d = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
              const arr = Array.isArray(d) ? d : (d.issues || d.tasks || d.items || []);
              console.log(Array.isArray(arr) ? arr.length : "unknown");
            } catch { console.log("unknown"); }
          ' "$LOCAL_FILE" 2>/dev/null || echo unknown)"
          if [ "$CNT" != "unknown" ] && [ "$CNT" -gt 0 ] 2>/dev/null; then
            OPEN_COUNT="$CNT"
            BACKLOG_SOURCE="local:$LOCAL_FILE"
            echo "[local-backlog] found $LOCAL_FILE ($OPEN_COUNT tasks/issues)"
          fi
        fi
        ;;
      *.md)
        CNT="$(grep -cE '^[[:space:]]*([-*][[:space:]]+\[[[:space:]]\]|[0-9]+\.[[:space:]]+|\#{2,3}[[:space:]]+(Task|Issue|Ticket|T[0-9]|#[0-9]))' "$LOCAL_FILE" 2>/dev/null || true)"
        if [ -n "$CNT" ] && [ "$CNT" -gt 0 ] 2>/dev/null; then
          OPEN_COUNT="$CNT"
          BACKLOG_SOURCE="local:$LOCAL_FILE"
          echo "[local-backlog] found $LOCAL_FILE (~$OPEN_COUNT tasks/issues)"
        fi
        ;;
    esac
  fi
fi

# 8. Quick Tier Recommendation (never blindly default to /goal when backlog size is unknown!)
echo ""
echo "=== SUGGESTED MODE ==="
if [ "$OPEN_COUNT" != "unknown" ] && [ "$OPEN_COUNT" -ge 15 ]; then
  echo "Recommended: Tier L (/goal /swarm + run_workflow) — $OPEN_COUNT open items detected ($BACKLOG_SOURCE)."
  echo "Models: Gemini 4 Neon (Coordinator + Reviewer) + Gemini 4 Hydrogen (Issue Workers)."
elif [ "$OPEN_COUNT" != "unknown" ] && [ "$OPEN_COUNT" -ge 4 ]; then
  echo "Recommended: Tier M (/goal /swarm Scoped Sprint) or Tier G (/goal) if budget-sensitive — $OPEN_COUNT open items detected ($BACKLOG_SOURCE)."
  echo "Models: Gemini 4 Neon (Coordinator + Reviewer) + Gemini 4 Hydrogen (Workers)."
elif [ "$OPEN_COUNT" != "unknown" ]; then
  echo "Recommended: Tier G (Single-Agent /goal) for focused builds ($OPEN_COUNT items in $BACKLOG_SOURCE), or Tier S (/swarm) for quick read-only parallel audits."
else
  echo "Recommended: Backlog count unavailable (no GitHub remote or local backlog file detected)."
  echo "Classify from task scope: 1-3 tasks -> Tier G (/goal); read-only parallel audit -> Tier S (/swarm); 4-15 tasks -> Tier M (/goal /swarm); 15+ issues -> Tier L (/goal /swarm + run_workflow)."
fi
