#!/bin/bash
source "$(dirname "$0")/env.sh"
sec() { echo; echo "== $1"; }
rd()  { [ -r "$1" ] && cat "$1" || echo "(indisponível)"; }

sec "data";            date -u +%Y-%m-%dT%H:%M:%SZ
sec "kernel";          uname -r
sec "SO";              (lsb_release -ds 2>/dev/null || grep PRETTY_NAME /etc/os-release)
sec "virtualização";   (systemd-detect-virt 2>/dev/null || echo "?")
sec "lscpu";           lscpu
sec "lscpu -e";        lscpu -e 2>/dev/null | head -80
sec "numactl -H";      (numactl -H 2>/dev/null || echo "numactl não instalado")
sec "memória";         free -h
sec "SMT";             rd /sys/devices/system/cpu/smt/control
sec "governor (cpu0)"; rd /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor
sec "turbo desligado? (intel_pstate/no_turbo)"; rd /sys/devices/system/cpu/intel_pstate/no_turbo
sec "boost (acpi-cpufreq)"; rd /sys/devices/system/cpu/cpufreq/boost
sec "carga";           uptime
sec "OVN";             (cd "$OVN_SRC" && git log -1 --format='%H %ad %s' --date=short && "$OVN_SRC/northd/ovn-northd" --version)
sec "OVS (submódulo)"; (cd "$OVS_SRC" && git log -1 --format='%H %ad' --date=short)
sec "configure OVN";   (grep -m1 '\$ ./configure' "$OVN_SRC/config.log" 2>/dev/null || echo "?")
sec "CFLAGS";          (grep -m1 '^CFLAGS' "$OVN_SRC/Makefile" 2>/dev/null || echo "?")
sec "gcc";             gcc --version | head -1
sec "prefixos de execução"; echo "NORTHD_PREFIX='$NORTHD_PREFIX'"; echo "DB_PREFIX='$DB_PREFIX'"; echo "LAB=$LAB"
