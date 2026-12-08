#!/usr/bin/env bash
# heartbeat.sh <turn-file> <role>
# Touches the turn file every 60 s while it is this role's turn, so the other side sees "alive".
# Exits by itself when the turn passes to someone else or the file is deleted.
f="$1"; me="$2"
while [ -f "$f" ]; do
  state="$(head -n1 "$f" | tr -d '[:space:]')"
  case "$state" in
    "$me") ;;
    Both:*) [ "$me" = Worker ] || exit 0 ;;
    *) exit 0 ;;
  esac
  touch "$f"; sleep 60
done
