#!/bin/bash
# M6 (effect off): idle CPU ticks over SECS seconds, one window per run.
# Usage: DISPLAY=:1 bash tools/m_idle.sh BIN [RUNS=5] [SECS=5]. Ticks = utime+stime from /proc/PID/stat.
D="$(cd "$(dirname "$0")" && pwd)"
. "$D/win_safe.sh"; . "$D/m_common.sh"
BIN="$1"; N="${2:-5}"; S="${3:-5}"
need_bin "$BIN" && need_n "$N" && need_n "$S" || { echo "usage: m_idle.sh BIN [RUNS] [SECS]" >&2; exit 2; }
hz=$(getconf CLK_TCK); all=""
for i in $(seq 1 "$N"); do
  win_start "$BIN" || { win_close; exit 1; }
  sleep 2                                   # settle: first frame, dialogs, cache
  a=$(cpu_ticks "$WIN_PID"); sleep "$S"; b=$(cpu_ticks "$WIN_PID")
  t=$((b - a))
  pct=$(awk -v t=$t -v h=$hz -v s=$S 'BEGIN{printf "%.2f", t*100/h/s}')
  echo "run $i: $t ticks over ${S} s (CLK_TCK=$hz) = ${pct} % CPU"
  win_close; all="$all$t"$'\n'
done
printf '%s' "$all" | stats "M6 idle ticks/${S}s" ticks
exit 0
