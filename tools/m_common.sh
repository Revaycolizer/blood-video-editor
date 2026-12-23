#!/bin/bash
# Shared measurement helpers. Source it: `. tools/m_common.sh`.
# Self-test: `bash tools/m_common.sh selftest`.
export TMPDIR="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"
export BVE_CACHE_DIR="${BVE_CACHE_DIR:-$TMPDIR/cache}"
mkdir -p "$BVE_CACHE_DIR"

now_ms() { echo $(( $(date +%s%N) / 1000000 )); }

# stats LABEL UNIT: numbers one per line on stdin -> "LABEL n=5 min=.. median=.. max=.. UNIT"
stats() {
  sort -g | awk -v l="$1" -v u="$2" '{v[NR]=$1}
    END{ if(NR==0){print l" n=0"; exit 1}
      m=(NR%2)?v[(NR+1)/2]:(v[NR/2]+v[NR/2+1])/2
      printf "%s n=%d min=%s median=%s max=%s %s\n", l, NR, v[1], m, v[NR], u }'
}

# need_bin PATH: refuse a missing or non-executable binary
need_bin() { [ -x "$1" ] || { echo "no such binary: $1" >&2; return 2; }; }

# need_n N: refuse anything but a positive integer
need_n() { case "$1" in ''|*[!0-9]*|0) echo "bad count: '$1'" >&2; return 2;; esac; }

# vm_kb PID FIELD: read VmHWM / VmRSS (kB) from /proc
vm_kb() { awk -v f="$2:" '$1==f{print $2}' "/proc/$1/status" 2>/dev/null; }

# cpu_ticks PID: utime+stime (fields 14+15 of /proc/PID/stat; comm may hold spaces)
cpu_ticks() { sed 's/^.*) //' "/proc/$1/stat" 2>/dev/null | awk '{print $12+$13}'; }

m_selftest() {
  local o
  o=$(printf '5\n1\n3\n' | stats t ms); [ "$o" = "t n=3 min=1 median=3 max=5 ms" ] && echo "PASS odd: $o" || echo "FAIL odd: $o"
  o=$(printf '4\n1\n2\n3\n' | stats t ms); [ "$o" = "t n=4 min=1 median=2.5 max=4 ms" ] && echo "PASS even: $o" || echo "FAIL even: $o"
  o=$(printf '' | stats t ms); [ "$o" = "t n=0" ] && echo "PASS empty: $o" || echo "FAIL empty: $o"
  need_n 0 2>/dev/null && echo "FAIL need_n 0" || echo "PASS need_n 0 refused"
  need_n x 2>/dev/null && echo "FAIL need_n x" || echo "PASS need_n x refused"
  [ "$(cpu_ticks $$)" -ge 0 ] 2>/dev/null && echo "PASS cpu_ticks self" || echo "FAIL cpu_ticks self"
  [ "$(vm_kb $$ VmHWM)" -gt 0 ] 2>/dev/null && echo "PASS vm_kb self" || echo "FAIL vm_kb self"
}
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  [ "$1" = selftest ] && { m_selftest; exit $?; }
  echo "usage: source this file, or: bash tools/m_common.sh selftest" >&2; exit 2
fi
