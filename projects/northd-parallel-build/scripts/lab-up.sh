#!/bin/bash
set -e
source "$(dirname "$0")/lib.sh"
SNAP=${1:--}; NT=${2:-1}; MODE=${3:-}

[ -d "$LAB" ] && die "$LAB já existe; rode lab-down.sh antes"
mkdir -p "$LAB"

if [ "$SNAP" != "-" ]; then
  [ -f "$SNAP" ] || die "snapshot não encontrado: $SNAP"
  cp "$SNAP" "$LAB/nb.db"
else
  ovsdb-tool create "$LAB/nb.db" "$OVN_SRC/ovn-nb.ovsschema"
fi
ovsdb-tool create "$LAB/sb.db" "$OVN_SRC/ovn-sb.ovsschema"

for db in nb sb; do
  $DB_PREFIX ovsdb-server --detach --no-chdir --pidfile=$LAB/$db.pid \
    --log-file=$LAB/$db.log --remote=punix:$LAB/$db.sock \
    --unixctl=$LAB/$db.ctl $LAB/$db.db >/dev/null 2>&1
done

EXTRA=()
[ "$MODE" = "paused" ] && EXTRA=(--dry-run)
start_northd northd "$NT" "${EXTRA[@]}"

if [ "$MODE" = "paused" ]; then
  wait_status northd "paused\|standby\|active" 30 || die "northd não respondeu"
else
  wait_status northd active 30 || die "northd não ficou active"
fi
echo "lab up: snapshot=$SNAP threads=$(ctl parallel-build/get-n-threads) status=$(ctl status | awk '{print $2}')" >&2
