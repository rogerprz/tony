#!/usr/bin/env bash
# wait-plan.sh <spec-doc> [max-seconds=900]
# Reviewer, after a spec is marked ready: blocks until the spec's newest Changelog entry
# "PLAN: <plan path> TURN: <turn path>" exists AND that turn file exists. Prints the turn path
# and exits 0. Prints NOCHANGE and exits 1 after max-seconds.
doc="$1"; max="${2:-900}"; t=0
while [ "$t" -lt "$max" ]; do
  turn=$(grep -oE 'TURN: [^[:space:]]+' "$doc" 2>/dev/null | head -n1 | sed 's/^TURN: //')
  [ -n "$turn" ] && [ -f "$turn" ] && { echo "$turn"; exit 0; }
  sleep 2; t=$((t+2))
done
echo NOCHANGE; exit 1
