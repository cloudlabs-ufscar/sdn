#!/bin/bash
set -e
source "$(dirname "$0")/lib.sh"
SNAP=$1; TAG=$2; REPS=${3:-5}; THREADS=${4:-"1 4"}; OUT=$5
[ -f "$SNAP" ] && [ -n "$TAG" ] && [ -n "$OUT" ] || die "uso: $0 SNAPSHOT TAG REPS \"THREADS\" SAIDA.csv"

csv_header "$OUT" "tag,rep,threads,lflows,first_northd_ms,first_northd_n,first_lflow_ms,first_lflow_n,first_dpgroup_ms,first_dpgroup_n,t_ready_ms,next_lflow_ms,next_lflow_n,next_dpgroup_ms,hwm_kb,rss_kb,ts"
log "startup: $TAG, threads=[$THREADS], reps=$REPS"

for r in $(seq 1 "$REPS"); do
  for t in $(order_for_rep "$r" "$THREADS"); do
    "$SCRIPTS_DIR/lab-down.sh" 2>/dev/null
    "$SCRIPTS_DIR/lab-up.sh" "$SNAP" "$t" paused
    ctl is-paused | grep -q true || die "northd não está pausado"
    enable_stopwatches
    ctl stopwatch/reset >/dev/null
    ts=$(now_ms)
    ctl resume >/dev/null
    wait_engine_run 600 || die "1º build não terminou"
    first="$(swget $SW_NORTHD),$(swget $SW_LFLOW),$(swget $SW_DPG)"
    NFL=$(wait_sb_stable 0.2 600) || die "SB não estabilizou"
    t_ready=$(( $(now_ms) - ts ))
    recompute_once
    next="$(swget $SW_LFLOW),$(swget $SW_DPG | cut -d, -f1)"
    echo "$TAG,$r,$t,$NFL,$first,$t_ready,$next,$(hwm_kb),$(rss_kb),$ts" >> "$OUT"
  done
  log "  rep $r/$REPS ok"
done
"$SCRIPTS_DIR/lab-down.sh" 2>/dev/null
