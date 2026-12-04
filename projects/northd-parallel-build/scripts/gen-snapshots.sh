#!/bin/bash
set -e
source "$(dirname "$0")/lib.sh"
SIZES=${1:-"100 200 400"}; EXTRA=${2:-}
OUT=$REPO_DIR/snapshots; mkdir -p "$OUT"

for n in $SIZES; do
  f=$OUT/nb-n$n.db
  if [ -f "$f" ]; then log "n=$n já existe, mantendo"; continue; fi
  "$SCRIPTS_DIR/lab-down.sh" 2>/dev/null
  "$SCRIPTS_DIR/lab-up.sh" - 1
  t0=$(now_ms)
  (cd "$OVN_SRC/tutorial" && python3 ovn-benchmark.py create -r unix:$LAB/nb.sock -n "$n" $EXTRA >/dev/null)
  ovsdb-client backup unix:$LAB/nb.sock OVN_Northbound > "$f"
  log "n=$n: $(du -h "$f" | cut -f1) em $(( $(now_ms) - t0 )) ms"
  echo "nb-n$n.db: ovn-benchmark.py create -n $n $EXTRA (OVN $(cd "$OVN_SRC" && git log -1 --format=%h))" >> "$OUT/params.txt"
done
"$SCRIPTS_DIR/lab-down.sh" 2>/dev/null
(cd "$OUT" && sha256sum nb-n*.db > SHA256SUMS)
cat "$OUT/SHA256SUMS"
