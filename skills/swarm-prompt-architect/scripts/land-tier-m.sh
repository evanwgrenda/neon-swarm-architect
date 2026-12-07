#!/usr/bin/env bash
# Portable macOS + Linux short-lock landing script for Tier M /goal /swarm sprints.
# Enforces Swarm Law #6:
#   1. Outside lock: clean worktree check -> rebase onto origin/main -> full verify
#   2. Acquire portable atomic `mkdir` lock (no Linux-only `flock` required)
#   3. Inside lock (<60s): verify main did not advance (exit 42 to retry outside lock),
#      run fast smoke check, push HEAD:refs/heads/<main>, release lock immediately
#   4. Outside lock: verify clean `git archive` of origin/<main> with NODE_ENV unset
#
# Usage:
#   bash land-tier-m.sh <task-id> [options]
# Options:
#   --fast-cmd "<cmd>"       Fast smoke command inside lock (<60s)
#   --full-cmd "<cmd>"       Full verify command outside lock & post-push
#   --live-cmd "<cmd>"       Optional live verification command post-push
#   --lock-dir "<path>"      Lock directory (default: <git-common-dir>/swarm-land/lock)
#   --events-file "<path>"   Zero-token JSONL telemetry log (default: <git-common-dir>/swarm-land/events.jsonl)
#   --remote "<name>"        Git remote (default: origin)
#   --main "<branch>"        Main branch name (default: main)
#
# Exit codes:
#   0  = Landed and post-push archive verified green
#   42 = origin/<main> moved while waiting for lock (caller should rebase outside lock & retry)
#   43 = Rebase conflict occurred outside lock (caller must resolve & re-verify outside lock)
#   1  = Verification failure, dirty tree, or lock timeout

set -euo pipefail

if [ "$#" -lt 1 ]; then
  echo "Usage: bash land-tier-m.sh <task-id> [--fast-cmd ...] [--full-cmd ...] [--live-cmd ...] [--lock-dir ...] [--events-file ...] [--remote origin] [--main main]" >&2
  exit 1
fi

TASK_ID="$1"
shift

FAST_CMD="${FAST_CMD:-}"
FULL_CMD="${FULL_CMD:-}"
LIVE_CMD="${LIVE_CMD:-}"
LOCK_DIR="${LOCK_DIR:-}"
EVENTS_FILE="${EVENTS_FILE:-}"
REMOTE="${REMOTE:-origin}"
MAIN_BRANCH="${MAIN_BRANCH:-main}"
LOCK_TIMEOUT_SEC="${LOCK_TIMEOUT_SEC:-120}"
STALE_LOCK_SEC="${STALE_LOCK_SEC:-300}"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --fast-cmd) FAST_CMD="$2"; shift 2 ;;
    --full-cmd) FULL_CMD="$2"; shift 2 ;;
    --live-cmd) LIVE_CMD="$2"; shift 2 ;;
    --lock-dir) LOCK_DIR="$2"; shift 2 ;;
    --events-file) EVENTS_FILE="$2"; shift 2 ;;
    --remote) REMOTE="$2"; shift 2 ;;
    --main) MAIN_BRANCH="$2"; shift 2 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

# Ensure we are inside a git worktree
if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "ERROR: must run inside a git working tree or worktree." >&2
  exit 1
fi

REPO_TOP="$(git rev-parse --show-toplevel)"
GIT_COMMON="$(cd "$(git rev-parse --git-common-dir)" && pwd)"
SWARM_STATE_DIR="$GIT_COMMON/swarm-land"

LOCK_DIR="${LOCK_DIR:-$SWARM_STATE_DIR/lock}"
EVENTS_FILE="${EVENTS_FILE:-$SWARM_STATE_DIR/events.jsonl}"
mkdir -p "$(dirname "$LOCK_DIR")" "$(dirname "$EVENTS_FILE")" 2>/dev/null || true

# Portable millisecond timestamp helper (macOS & Linux)
now_ms() {
  if command -v node >/dev/null 2>&1; then
    node -e 'process.stdout.write(String(Date.now()))'
  elif command -v python3 >/dev/null 2>&1; then
    python3 -c 'import time,sys; sys.stdout.write(str(int(time.time()*1000)))'
  else
    printf '%s000' "$(date +%s)"
  fi
}

log_event() {
  local event="$1"
  local detail="${2:-}"
  local ts
  ts="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
  mkdir -p "$(dirname "$EVENTS_FILE")" 2>/dev/null || true
  printf '{"ts":"%s","task":"%s","event":"%s","detail":"%s"}\n' \
    "$ts" "$TASK_ID" "$event" "$(printf '%s' "$detail" | tr '"' "'" | tr '\n' ' ')" >> "$EVENTS_FILE"
}

# Auto-detect verify commands if not explicitly provided
detect_commands() {
  cd "$REPO_TOP"
  if [ -z "$FULL_CMD" ]; then
    if [ -f package.json ] && command -v node >/dev/null 2>&1; then
      if node -e 'const s=require("./package.json").scripts||{}; process.exit(s.verify?0:1)' 2>/dev/null; then
        FULL_CMD="npm run verify"
      elif node -e 'const s=require("./package.json").scripts||{}; process.exit(s.test?0:1)' 2>/dev/null; then
        FULL_CMD="npm test"
      fi
    elif [ -f Makefile ]; then
      if grep -qE '^verify:' Makefile; then
        FULL_CMD="make verify"
      elif grep -qE '^test:' Makefile; then
        FULL_CMD="make test"
      fi
    fi
  fi

  if [ -z "$FAST_CMD" ]; then
    if [ -f package.json ] && command -v node >/dev/null 2>&1; then
      if node -e 'const s=require("./package.json").scripts||{}; process.exit(s["verify:fast"]?0:1)' 2>/dev/null; then
        FAST_CMD="npm run verify:fast"
      elif node -e 'const s=require("./package.json").scripts||{}; process.exit(s["verify-fast"]?0:1)' 2>/dev/null; then
        FAST_CMD="npm run verify-fast"
      elif node -e 'const s=require("./package.json").scripts||{}; process.exit(s.smoke?0:1)' 2>/dev/null; then
        FAST_CMD="npm run smoke"
      fi
    elif [ -f Makefile ]; then
      if grep -qE '^verify-fast:' Makefile; then
        FAST_CMD="make verify-fast"
      elif grep -qE '^smoke:' Makefile; then
        FAST_CMD="make smoke"
      fi
    fi
  fi

  FAST_CMD="${FAST_CMD:-$FULL_CMD}"
}

detect_commands

if [ -z "$FULL_CMD" ]; then
  echo "ERROR: could not auto-detect full verify command; pass --full-cmd \"<cmd>\"." >&2
  exit 1
fi

LOCK_HELD="false"
ARCHIVE_TMP=""

cleanup() {
  if [ "$LOCK_HELD" = "true" ]; then
    rm -rf "$LOCK_DIR" 2>/dev/null || true
    LOCK_HELD="false"
  fi
  if [ -n "$ARCHIVE_TMP" ] && [ -d "$ARCHIVE_TMP" ]; then
    rm -rf "$ARCHIVE_TMP" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

cd "$REPO_TOP"

# 1. Require clean worktree before rebase & landing
if [ -n "$(git status --porcelain)" ]; then
  echo "ERROR: working tree is dirty. Commit or clean changes before running land-tier-m.sh." >&2
  log_event "aborted_dirty_tree" "uncommitted files present"
  exit 1
fi

# 2. Outside lock: fetch & rebase onto latest origin/main
git fetch "$REMOTE" "$MAIN_BRANCH" --quiet
if ! git merge-base --is-ancestor "$REMOTE/$MAIN_BRANCH" HEAD; then
  log_event "rebase_start" "rebasing onto $REMOTE/$MAIN_BRANCH outside lock"
  if ! git rebase "$REMOTE/$MAIN_BRANCH"; then
    git rebase --abort 2>/dev/null || true
    log_event "rebase_conflict" "conflict detected outside lock"
    echo "CONFLICT: rebase onto $REMOTE/$MAIN_BRANCH conflicted. Resolve outside lock, re-run full verify, and re-run land-tier-m.sh." >&2
    exit 43
  fi
  log_event "rebase_ok" "rebased cleanly onto $REMOTE/$MAIN_BRANCH"
fi

# 3. Outside lock: full verification on rebased branch
log_event "pre_lock_verify_start" "$FULL_CMD"
if ! env -u NODE_ENV bash -c "$FULL_CMD"; then
  log_event "pre_lock_verify_failed" "$FULL_CMD"
  echo "ERROR: pre-lock full verify failed ($FULL_CMD)." >&2
  exit 1
fi
log_event "pre_lock_verify_ok" "$FULL_CMD"

# 4. Acquire portable atomic mkdir lock (with stale-lock recovery)
WAIT_START_SEC="$(date +%s)"
while ! mkdir "$LOCK_DIR" 2>/dev/null; do
  NOW_SEC="$(date +%s)"
  ELAPSED=$((NOW_SEC - WAIT_START_SEC))
  if [ "$ELAPSED" -ge "$LOCK_TIMEOUT_SEC" ]; then
    log_event "lock_timeout" "waited ${ELAPSED}s on $LOCK_DIR"
    echo "ERROR: timed out after ${ELAPSED}s waiting for lock $LOCK_DIR." >&2
    exit 1
  fi

  # Check stale lock
  if [ -f "$LOCK_DIR/owner" ]; then
    OWNER_PID="$(awk 'NR==1{print $1}' "$LOCK_DIR/owner" 2>/dev/null || echo "")"
    OWNER_TS="$(awk 'NR==1{print $2}' "$LOCK_DIR/owner" 2>/dev/null || echo "0")"
    LOCK_AGE=$((NOW_SEC - OWNER_TS))
    if [ -n "$OWNER_PID" ] && ! kill -0 "$OWNER_PID" 2>/dev/null && [ "$LOCK_AGE" -ge 5 ]; then
      log_event "stale_lock_cleared" "dead pid=$OWNER_PID age=${LOCK_AGE}s"
      rm -rf "$LOCK_DIR" 2>/dev/null || true
      continue
    elif [ "$LOCK_AGE" -ge "$STALE_LOCK_SEC" ]; then
      log_event "stale_lock_cleared" "expired age=${LOCK_AGE}s"
      rm -rf "$LOCK_DIR" 2>/dev/null || true
      continue
    fi
  fi
  sleep 0.25
done

LOCK_HELD="true"
printf '%s %s %s\n' "$$" "$(date +%s)" "$TASK_ID" > "$LOCK_DIR/owner"
LOCK_START_MS="$(now_ms)"
log_event "lock_acquired" "$LOCK_DIR"

# 5. Inside short lock: verify origin/main didn't advance -> fast smoke -> push -> release
git fetch "$REMOTE" "$MAIN_BRANCH" --quiet
if ! git merge-base --is-ancestor "$REMOTE/$MAIN_BRANCH" HEAD; then
  LOCK_END_MS="$(now_ms)"
  HOLD_MS=$((LOCK_END_MS - LOCK_START_MS))
  rm -rf "$LOCK_DIR" 2>/dev/null || true
  LOCK_HELD="false"
  log_event "retry_needed_main_moved" "hold_ms=${HOLD_MS}"
  echo "RETRY (42): $REMOTE/$MAIN_BRANCH advanced while waiting for lock. Rebase outside lock and retry." >&2
  exit 42
fi

if ! env -u NODE_ENV bash -c "$FAST_CMD"; then
  LOCK_END_MS="$(now_ms)"
  HOLD_MS=$((LOCK_END_MS - LOCK_START_MS))
  rm -rf "$LOCK_DIR" 2>/dev/null || true
  LOCK_HELD="false"
  log_event "smoke_failed" "cmd=$FAST_CMD hold_ms=${HOLD_MS}"
  echo "ERROR: in-lock fast smoke failed ($FAST_CMD)." >&2
  exit 1
fi
log_event "smoke_passed" "$FAST_CMD"

SHA="$(git rev-parse --short=7 HEAD)"
if ! git push "$REMOTE" "HEAD:refs/heads/$MAIN_BRANCH"; then
  LOCK_END_MS="$(now_ms)"
  HOLD_MS=$((LOCK_END_MS - LOCK_START_MS))
  rm -rf "$LOCK_DIR" 2>/dev/null || true
  LOCK_HELD="false"
  log_event "push_rejected" "sha=$SHA hold_ms=${HOLD_MS}"
  echo "RETRY (42): push rejected by $REMOTE/$MAIN_BRANCH." >&2
  exit 42
fi

LOCK_END_MS="$(now_ms)"
HOLD_MS=$((LOCK_END_MS - LOCK_START_MS))
rm -rf "$LOCK_DIR" 2>/dev/null || true
LOCK_HELD="false"
log_event "pushed_and_unlocked" "sha=$SHA hold_ms=${HOLD_MS}"

# 6. Outside lock: verify clean archive of origin/main (with NODE_ENV unset)
git fetch "$REMOTE" "$MAIN_BRANCH" --quiet
ARCHIVE_TMP="$(mktemp -d "${TMPDIR:-/tmp}/swarm-postpush-XXXXXX")"
git archive "$REMOTE/$MAIN_BRANCH" | tar -x -C "$ARCHIVE_TMP"

# Symlink node_modules if present in repo so zero-install post-push verify works cleanly
if [ -d "$REPO_TOP/node_modules" ] && [ ! -e "$ARCHIVE_TMP/node_modules" ]; then
  ln -s "$REPO_TOP/node_modules" "$ARCHIVE_TMP/node_modules"
fi

log_event "post_push_verify_start" "sha=$SHA cmd=$FULL_CMD"
if ! (cd "$ARCHIVE_TMP" && env -u NODE_ENV bash -c "$FULL_CMD"); then
  log_event "post_push_verify_failed" "sha=$SHA cmd=$FULL_CMD"
  echo "REGRESSION: post-push clean archive full verify FAILED on $REMOTE/$MAIN_BRANCH ($SHA)! File P1 regression immediately." >&2
  exit 1
fi

if [ -n "$LIVE_CMD" ]; then
  if ! (cd "$ARCHIVE_TMP" && env -u NODE_ENV bash -c "$LIVE_CMD"); then
    log_event "post_push_live_failed" "sha=$SHA cmd=$LIVE_CMD"
    echo "REGRESSION: post-push clean archive live verify FAILED on $REMOTE/$MAIN_BRANCH ($SHA)! File P1 regression immediately." >&2
    exit 1
  fi
fi

log_event "post_push_verify_ok" "sha=$SHA hold_ms=${HOLD_MS}"
echo "LANDED $TASK_ID sha=$SHA lock_hold_ms=${HOLD_MS} post_push_verify=PASS"
