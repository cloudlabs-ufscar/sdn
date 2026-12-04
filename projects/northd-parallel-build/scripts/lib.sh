source "$(dirname "${BASH_SOURCE[0]}")/env.sh"

die() { echo "ERRO: $*" >&2; exit 1; }
log() { echo "[$(date +%H:%M:%S)] $*" >&2; }

ctl() { local name=${CTL_NAME:-northd}; ovn-appctl -t "$LAB/$name.ctl" "$@"; }

nfl() { ovn-sbctl --db=unix:$LAB/sb.sock --bare --columns=_uuid list Logical_Flow 2>/dev/null | grep -c .; }
sb_sync() { ovn-nbctl --db=unix:$LAB/nb.sock --timeout=${1:-600} --wait=sb sync >/dev/null 2>&1; }

now_ms() { date +%s%3N; }

sid() { ctl inc-engine/list-stopwatches | awk -v n="$1" '$1==n && $2=="->"{print $3; exit}'; }

swget() { ctl stopwatch/show "$1" 2>/dev/null | awk '/Total samples/{s=$3} /Maximum/{m=$2} END{printf "%s,%s", m, (s==""?0:s)}'; }
swn()   { ctl stopwatch/show "$1" 2>/dev/null | awk '/Total samples/{print $3; f=1} END{if(!f) print 0}'; }

enable_stopwatches() {
  local n
  for n in northd lflow dp_group; do ctl inc-engine/enable-stopwatch $n >/dev/null; done
  SW_NORTHD=$(sid northd); SW_LFLOW=$(sid lflow); SW_DPG=$(sid dp_group)
  [ -n "$SW_LFLOW" ] && [ -n "$SW_DPG" ] && [ -n "$SW_NORTHD" ] || die "stopwatches não encontrados"
}

wait_engine_run() {
  local to=${1:-120} i
  for i in $(seq $((to * 20))); do
    [ "$(swn $SW_LFLOW)" -ge 1 ] && [ "$(swn $SW_DPG)" -ge 1 ] && return 0
    sleep 0.05
  done
  return 1
}

recompute_once() {
  ctl stopwatch/reset >/dev/null
  ctl inc-engine/clear-stats >/dev/null
  ctl inc-engine/recompute >/dev/null
  wait_engine_run 300 || die "recompute não terminou"
}

wait_sb_stable() {
  local interval=${1:-1} to=${2:-300} prev=-1 cur i
  local n=$(awk -v t="$to" -v i="$interval" 'BEGIN{printf "%d", t/i}')
  for i in $(seq "$n"); do
    cur=$(nfl)
    if [ "$cur" -gt 0 ] && [ "$cur" -eq "$prev" ]; then echo "$cur"; return 0; fi
    prev=$cur; sleep "$interval"
  done
  return 1
}

cpu_stat() { awk '/^cpu /{t=0; for(i=2;i<=9;i++) t+=$i; print $9, t}' /proc/stat; }
steal_pct() { awk -v a="$1" -v b="$3" -v c="$2" -v d="$4" 'BEGIN{ if (d>c) printf "%.2f", 100*(b-a)/(d-c); else print "0.00"}'; }

pid_of() { cat "$LAB/${1:-northd}.pid"; }
rss_kb() { awk '/^VmRSS/{print $2}' /proc/$(pid_of "$1")/status; }
hwm_kb() { awk '/^VmHWM/{print $2}' /proc/$(pid_of "$1")/status; }

start_northd() {
  local name=$1 nt=$2; shift 2
  $NORTHD_PREFIX ovn-northd --detach --no-chdir --pidfile=$LAB/$name.pid \
    --log-file=$LAB/$name.log --unixctl=$LAB/$name.ctl \
    --ovnnb-db=unix:$LAB/nb.sock --ovnsb-db=unix:$LAB/sb.sock \
    --n-threads=$nt "$@" >/dev/null 2>&1
}

wait_status() {
  local name=$1 want=$2 to=${3:-30} i
  for i in $(seq $((to * 10))); do
    CTL_NAME=$name ctl status 2>/dev/null | grep -qi "$want" && return 0
    sleep 0.1
  done
  return 1
}

order_for_rep() { if [ $(( $1 % 2 )) -eq 0 ]; then echo $2 | tr ' ' '\n' | tac | tr '\n' ' '; else echo $2; fi; }

csv_header() { [ -s "$1" ] || echo "$2" > "$1"; }
