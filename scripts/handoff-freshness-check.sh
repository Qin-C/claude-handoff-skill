#!/usr/bin/env bash
# handoff-freshness-check.sh — /handoff Step 7 state-rot guard.
#
# Verifies this /handoff actually refreshed the state source-of-truth:
# the current track's `last_updated` in .claude/active-tracks.yaml == today.
# Turns "did the session remember to update state?" from a silent skip into a visible FAIL.
#
# Why: it's easy to let fast-changing project state (HEAD, latest-turn, feature list)
# silently freeze. This skill keeps state in active-tracks.yaml (not inlined in CLAUDE.md);
# this script mechanically enforces that it got bumped. Reads only git + the YAML —
# no external dependency, runs in any git repo.
#
# Usage:
#   bash scripts/handoff-freshness-check.sh <track-id>   # strong: that track must be updated today
#   bash scripts/handoff-freshness-check.sh              # weak: any track updated today
#
# Exit: 0 = PASS · 1 = FAIL (state not refreshed) · 2 = usage/env error

set -uo pipefail

ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" || {
  echo "❌ handoff-freshness: not inside a git repo, cannot check" >&2
  exit 2
}
TRACKS="$ROOT/.claude/active-tracks.yaml"
TODAY="$(date +%Y-%m-%d)"
TRACK_ID="${1:-}"

# Single-stream project (no active-tracks.yaml) → N/A, PASS
if [[ ! -f "$TRACKS" ]]; then
  echo "✅ handoff-freshness: no active-tracks.yaml (single-stream project), skipping"
  exit 0
fi

# Read a track's last_updated (awk scans by '- id:' block boundary; covers tracks[] and ad_hoc_sessions[])
track_last_updated() {
  awk -v tid="$1" '
    /^[[:space:]]*-[[:space:]]*id:/ {
      v = $0
      sub(/^[[:space:]]*-[[:space:]]*id:[[:space:]]*/, "", v)
      sub(/[[:space:]]*$/, "", v)
      cur = (v == tid)
    }
    cur && /last_updated:/ {
      d = $0
      sub(/.*last_updated:[[:space:]]*/, "", d)
      sub(/[[:space:]].*$/, "", d)
      sub(/[[:space:]]*$/, "", d)
      print d
      exit
    }
  ' "$TRACKS"
}

if [[ -n "$TRACK_ID" ]]; then
  # ── strong check: named track must be updated today ──
  LU="$(track_last_updated "$TRACK_ID")"
  if [[ -z "$LU" ]]; then
    echo "❌ handoff-freshness: track '$TRACK_ID' not found in active-tracks.yaml" >&2
    echo "   → typo in the id? or a new track you forgot to add? add this session's track to tracks[] or ad_hoc_sessions[]" >&2
    exit 1
  fi
  if [[ "$LU" != "$TODAY" ]]; then
    echo "❌ handoff-freshness: track '$TRACK_ID' last_updated=$LU, not today ($TODAY)" >&2
    echo "   → state-rot guard: Step 3b must bump this track's last_updated to $TODAY and refresh next_action" >&2
    exit 1
  fi
  echo "✅ handoff-freshness: track '$TRACK_ID' last_updated=$TODAY (state SoT refreshed)"
  exit 0
else
  # ── weak fallback: any track updated today ──
  if grep -qE "last_updated:[[:space:]]*${TODAY}([[:space:]\"]|$)" "$TRACKS"; then
    echo "✅ handoff-freshness: active-tracks.yaml has a track updated today ($TODAY) (weak check)"
    echo "   ⚠ no track-id passed, only checked 'some track updated today'. Strong: bash scripts/handoff-freshness-check.sh <track-id>"
    exit 0
  fi
  echo "❌ handoff-freshness: no track in active-tracks.yaml has last_updated=$TODAY" >&2
  echo "   → Step 3b missed refreshing the state SoT. Bump this session's track last_updated to $TODAY" >&2
  exit 1
fi
