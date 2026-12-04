#!/bin/bash
set -e
source "$(dirname "$0")/lib.sh"
SNAP=$1; THREADS=${2:-"1 4"}; DIR=$3
[ -f "$SNAP" ] && [ -n "$DIR" ] || die "uso: $0 SNAPSHOT \"THREADS\" DIR_SAIDA"
mkdir -p "$DIR"

NORMALIZE='s/ecmp_reply_port = [0-9]+/ecmp_reply_port = X/g'

dump() {
  ovn-sbctl --db=unix:$LAB/sb.sock lflow-list \
  | awk '/^Datapath:/{dp=$2" "$NF} /table=/{print dp" "$0}' \
  | sed -E "$NORMALIZE" | sort
}

CSV=$DIR/correcao.csv
csv_header "$CSV" "snapshot,threads,lflows,linhas_expandidas,sha_fresh,sha_recompute"
for t in $THREADS; do
  "$SCRIPTS_DIR/lab-down.sh" 2>/dev/null
  "$SCRIPTS_DIR/lab-up.sh" "$SNAP" "$t"
  NFL=$(wait_sb_stable 0.5 600) || die "SB não estabilizou"
  dump > "$DIR/fresh_t$t.txt"
  enable_stopwatches
  recompute_once; recompute_once
  dump > "$DIR/recompute_t$t.txt"
  echo "$(basename "$SNAP"),$t,$NFL,$(wc -l < "$DIR/fresh_t$t.txt"),$(sha256sum < "$DIR/fresh_t$t.txt" | cut -c1-16),$(sha256sum < "$DIR/recompute_t$t.txt" | cut -c1-16)" >> "$CSV"
done
"$SCRIPTS_DIR/lab-down.sh" 2>/dev/null

n=$(tail -n +2 "$CSV" | grep "$(basename "$SNAP")" | awk -F, '{print $5; print $6}' | sort -u | wc -l)
if [ "$n" -eq 1 ]; then
  echo "CORRECAO OK: $(basename "$SNAP") equivalente para threads [$THREADS]"
  rm -f "$DIR"/fresh_t*.txt "$DIR"/recompute_t*.txt
else
  base=$(echo $THREADS | awk '{print $1}')
  for t in $THREADS; do
    for k in fresh recompute; do
      diff "$DIR/fresh_t$base.txt" "$DIR/${k}_t$t.txt" > "$DIR/diff_${k}_t$t.txt" || true
    done
  done
  echo "CORRECAO DIVERGENTE: veja $DIR/diff_*.txt (pode ser um novo ID dinâmico a normalizar)"
  exit 2
fi
