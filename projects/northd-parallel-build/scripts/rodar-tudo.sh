#!/bin/bash
set -e
source "$(dirname "$0")/lib.sh"
: "${SIZES:=100 200 400 800}"
: "${THREADS:=1 2 4 8 16 32}"
: "${REPS:=10}"
: "${SU_THREADS:=1 4 16}"
: "${SU_REPS:=5}"
: "${SU_SIZES:=400}"
: "${ETAPAS:=ambiente snapshots correcao recompute startup failover resumo}"

RUN=${RUN:-$REPO_DIR/dados/$(hostname -s)-$(date +%Y%m%d-%H%M)}
mkdir -p "$RUN"
exec > >(tee -a "$RUN/log.txt") 2>&1
has() { [[ " $ETAPAS " == *" $1 "* ]]; }
SNAP() { echo "$REPO_DIR/snapshots/nb-n$1.db"; }

log "campanha em $RUN"
log "SIZES=[$SIZES] THREADS=[$THREADS] REPS=$REPS SU_SIZES=[$SU_SIZES] SU_THREADS=[$SU_THREADS] SU_REPS=$SU_REPS"
log "NORTHD_PREFIX='$NORTHD_PREFIX' DB_PREFIX='$DB_PREFIX'"
cat > "$RUN/parametros.txt" <<EOF
SIZES=$SIZES
THREADS=$THREADS
REPS=$REPS
SU_SIZES=$SU_SIZES
SU_THREADS=$SU_THREADS
SU_REPS=$SU_REPS
NORTHD_PREFIX=$NORTHD_PREFIX
DB_PREFIX=$DB_PREFIX
EOF

has ambiente  && "$SCRIPTS_DIR/coleta-ambiente.sh" > "$RUN/ambiente.txt"
has snapshots && "$SCRIPTS_DIR/gen-snapshots.sh" "$(echo $SIZES $SU_SIZES | tr ' ' '\n' | sort -nu | tr '\n' ' ')"

if has correcao; then
  for n in $SU_SIZES; do
    "$SCRIPTS_DIR/correcao.sh" "$(SNAP $n)" "$(echo $(echo $THREADS | awk '{print $1}') $SU_THREADS | tr ' ' '\n' | sort -nu | tr '\n' ' ')" "$RUN/correcao-n$n" \
      || log "AVISO: correção divergente em n=$n (a campanha continua; analise os diffs)"
  done
fi

if has recompute; then
  for n in $SIZES; do
    "$SCRIPTS_DIR/exp-recompute.sh" "$(SNAP $n)" "n$n" "$REPS" "$THREADS" "$RUN/recompute.csv" \
      || log "AVISO: exp-recompute.sh falhou em n=$n (a campanha continua)"
  done
fi

if has startup; then
  for n in $SU_SIZES; do
    "$SCRIPTS_DIR/exp-startup.sh" "$(SNAP $n)" "n$n" "$SU_REPS" "$SU_THREADS" "$RUN/startup.csv" \
      || log "AVISO: exp-startup.sh falhou em n=$n (a campanha continua)"
  done
fi

if has failover; then
  for n in $SU_SIZES; do
    "$SCRIPTS_DIR/exp-failover.sh" "$(SNAP $n)" "n$n" "$SU_REPS" "$SU_THREADS" "$RUN/failover.csv" \
      || log "AVISO: exp-failover.sh falhou em n=$n (a campanha continua)"
  done
fi

if has resumo; then
  files=$(ls "$RUN"/recompute.csv "$RUN"/startup.csv "$RUN"/failover.csv 2>/dev/null || true)
  [ -n "$files" ] && python3 "$SCRIPTS_DIR/resumo.py" $files > "$RUN/resumo.md"
  cat "$RUN/resumo.md" 2>/dev/null
fi
log "fim: $RUN"
