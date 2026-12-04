#!/bin/bash
set -e
source "$(dirname "$0")/lib.sh"
SNAP=$1; TAG=$2; REPS=${3:-5}; THREADS=${4:-"1 2 4"}; OUT=$5
[ -f "$SNAP" ] && [ -n "$TAG" ] && [ -n "$OUT" ] || die "uso: $0 SNAPSHOT TAG REPS \"THREADS\" SAIDA.csv"

csv_header "$OUT" "tag,rep,threads,lflows,northd_ms,northd_n,lflow_ms,lflow_n,dpgroup_ms,dpgroup_n,rss_kb,ts,steal_pct"

"$SCRIPTS_DIR/lab-down.sh" 2>/dev/null
"$SCRIPTS_DIR/lab-up.sh" "$SNAP" 1
NFL=$(wait_sb_stable 1 600) || die "SB não estabilizou"
enable_stopwatches
recompute_once
log "recompute: $TAG, $NFL lflows, threads=[$THREADS], reps=$REPS"

for r in $(seq 1 "$REPS"); do
  for t in $(order_for_rep "$r" "$THREADS"); do
    ctl parallel-build/set-n-threads "$t" >/dev/null
    recompute_once
    read s0 c0 < <(cpu_stat); ts=$(now_ms)
    recompute_once
    read s1 c1 < <(cpu_stat)
    echo "$TAG,$r,$t,$NFL,$(swget $SW_NORTHD),$(swget $SW_LFLOW),$(swget $SW_DPG),$(rss_kb),$ts,$(steal_pct $s0 $c0 $s1 $c1)" >> "$OUT"
  done
  log "  rep $r/$REPS ok"
done

[ "$(nfl)" -eq "$NFL" ] || log "AVISO: nº de lflows mudou durante o experimento ($NFL -> $(nfl))"
"$SCRIPTS_DIR/lab-down.sh" 2>/dev/null
