#!/bin/bash
set -e
source "$(dirname "$0")/lib.sh"
SNAP=$1; TAG=$2; REPS=${3:-5}; THREADS=${4:-"1 4"}; OUT=$5
STANDBY_WAIT=${STANDBY_WAIT:-5}
[ -f "$SNAP" ] && [ -n "$TAG" ] && [ -n "$OUT" ] || die "uso: $0 SNAPSHOT TAG REPS \"THREADS\" SAIDA.csv"

csv_header "$OUT" "tag,rep,threads,lflows,standby_lflow_n,t_active_ms,first_northd_ms,first_northd_n,first_lflow_ms,first_lflow_n,first_dpgroup_ms,first_dpgroup_n,next_lflow_ms,next_lflow_n,next_dpgroup_ms,ts"
log "failover: $TAG, threads=[$THREADS], reps=$REPS"

for r in $(seq 1 "$REPS"); do
  for t in $(order_for_rep "$r" "$THREADS"); do
    "$SCRIPTS_DIR/lab-down.sh" 2>/dev/null
    "$SCRIPTS_DIR/lab-up.sh" "$SNAP" "$t"
    NFL=$(wait_sb_stable 0.5 600) || die "SB não estabilizou"

    start_northd northd2 "$t"
    wait_status northd2 standby 30 || die "northd2 não ficou standby"
    export CTL_NAME=northd2
    enable_stopwatches
    ctl stopwatch/reset >/dev/null
    ctl inc-engine/clear-stats >/dev/null
    sleep "$STANDBY_WAIT"
    standby_n=$(swn $SW_LFLOW)
    ctl stopwatch/reset >/dev/null

    ts=$(now_ms)
    kill "$(pid_of northd)"
    wait_status northd2 active 60 || die "northd2 não assumiu"
    t_active=$(( $(now_ms) - ts ))
    wait_engine_run 600 || die "1º build do standby não terminou"
    first="$(swget $SW_NORTHD),$(swget $SW_LFLOW),$(swget $SW_DPG)"

    recompute_once
    next="$(swget $SW_LFLOW),$(swget $SW_DPG | cut -d, -f1)"
    unset CTL_NAME
    echo "$TAG,$r,$t,$NFL,$standby_n,$t_active,$first,$next,$ts" >> "$OUT"
  done
  log "  rep $r/$REPS ok"
done
"$SCRIPTS_DIR/lab-down.sh" 2>/dev/null
