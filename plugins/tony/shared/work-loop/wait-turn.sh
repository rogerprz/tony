#!/usr/bin/env bash
# wait-turn.sh <turn-file> <role> [max-seconds=900] [seen=0] [doc]
# Blocks, costing no model tokens, until something needs this role. Prints one line and exits:
#   DONE        the doc is ready (state Done)
#   YOUR_MOVE   the turn file names this role
#   ITEM <n>    Reviewer only: Worker finished item n (state Both:n, n differs from [seen])
#   ANSWERED    state Human, [doc] given, and no empty "ANSWER:" line is left (or one was filled in since start)
#   STALLED     the other side's heartbeat (file mtime) is older than $WAIT_STALL seconds (default 600)
#   NOCHANGE    max-seconds passed with nothing to do
# A missing turn file is not an error: it is waited on until it appears.
# On YOUR_MOVE it also starts heartbeat.sh itself, so the other side sees this role alive
# without the model having to remember.
f="$1"; me="$2"; max="${3:-900}"; seen="${4:-0}"; doc="$5"; t=0
stall="${WAIT_STALL:-600}"
hb="$(dirname "$0")/heartbeat.sh"
beat() { if command -v setsid >/dev/null 2>&1; then setsid nohup "$hb" "$f" "$me" >/dev/null 2>&1 </dev/null & else nohup "$hb" "$f" "$me" >/dev/null 2>&1 </dev/null & fi; }
mtime() { stat -c %Y "$1" 2>/dev/null || stat -f %m "$1" 2>/dev/null || echo 0; }  # GNU first, then BSD
unanswered() {  # count of ANSWER: lines with nothing after them; -1 if no doc was given
  [ -f "$doc" ] || { echo -1; return; }
  local c
  c=$(grep -cE '^[[:space:]]*(-[[:space:]]*)?ANSWER:[[:space:]]*$' "$doc" 2>/dev/null)
  echo "${c:-0}"
}
base=$(unanswered)
while [ "$t" -lt "$max" ]; do
  if [ -f "$f" ]; then
    state="$(head -n1 "$f" | tr -d '[:space:]')"
    case "$state" in
      Done) echo DONE; exit 0 ;;
      "$me") beat; echo YOUR_MOVE; exit 0 ;;
      Both:*)
        n="${state#Both:}"
        if [ "$me" = Reviewer ] && [ "$n" != "$seen" ]; then echo "ITEM $n"; exit 0; fi ;;
      Human)
        u=$(unanswered)
        [ "$u" -ge 0 ] && { [ "$u" -eq 0 ] || [ "$u" -lt "$base" ]; } && { echo ANSWERED; exit 0; } ;;
    esac
    if [ "$state" != Human ]; then
      age=$(( $(date +%s) - $(mtime "$f") ))
      [ "$age" -gt "$stall" ] && { echo STALLED; exit 0; }
    fi
  fi
  sleep 2; t=$((t+2))
done
echo NOCHANGE
