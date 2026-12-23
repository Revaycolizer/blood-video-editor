#!/bin/bash
# M8 binary size (bytes) and M9 idle RSS (kB) over RUNS windows. Idle baseline, not a session peak
# (that is tools/m9_session.sh). Usage: DISPLAY=:1 bash tools/m_size_mem.sh BIN [RUNS=5]
# RSS comes from /proc/PID/status (VmRSS, VmHWM) of the window process after 3 s idle. /usr/bin/time -v is
# not used: it wraps the binary, and win_close kills only the own PID, which would orphan the wrapped window.
D="$(cd "$(dirname "$0")" && pwd)"
. "$D/win_safe.sh"; . "$D/m_common.sh"
BIN="$1"; N="${2:-5}"
need_bin "$BIN" && need_n "$N" || { echo "usage: m_size_mem.sh BIN [RUNS]" >&2; exit 2; }
echo "M8 size: $(stat -c %s "$BIN") bytes"
rss=""; hwm=""
for i in $(seq 1 "$N"); do
  win_start "$BIN" || { win_close; exit 1; }
  sleep 3
  r=$(vm_kb "$WIN_PID" VmRSS); h=$(vm_kb "$WIN_PID" VmHWM)
  echo "run $i: VmRSS=${r} kB VmHWM=${h} kB"
  win_close; rss="$rss$r"$'\n'; hwm="$hwm$h"$'\n'
done
printf '%s' "$rss" | stats "M9 idle RSS" kB
printf '%s' "$hwm" | stats "M9 idle peak(HWM)" kB
exit 0
