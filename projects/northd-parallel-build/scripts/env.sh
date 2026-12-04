: "${OVN_SRC:=$HOME/ovn}"
: "${OVS_SRC:=$OVN_SRC/ovs}"
: "${LAB:=/dev/shm/ovnlab}"

: "${NORTHD_PREFIX:=}"
: "${DB_PREFIX:=}"

export OVN_SRC OVS_SRC LAB NORTHD_PREFIX DB_PREFIX
export D=$LAB
export PATH=$OVN_SRC/utilities:$OVN_SRC/northd:$OVS_SRC/ovsdb:$OVS_SRC/utilities:$PATH
export PYTHONPATH=$OVS_SRC/python

SCRIPTS_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO_DIR=$(dirname "$SCRIPTS_DIR")
export SCRIPTS_DIR REPO_DIR
