#!/bin/bash
source "$(dirname "$0")/env.sh"
for p in "$LAB"/*.pid; do
  [ -f "$p" ] && kill "$(cat "$p")" 2>/dev/null
done
for i in $(seq 50); do
  pgrep -f "$LAB/" >/dev/null || break
  sleep 0.1
done
pkill -9 -f "$LAB/" 2>/dev/null
rm -rf "$LAB"
echo "lab down" >&2
