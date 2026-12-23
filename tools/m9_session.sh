#!/bin/bash
# M9 peak memory over one scripted session (UI-SAFE: windows only via tools/win_safe.sh, own PID, killed after).
# Usage: DISPLAY=:1 bash tools/m9_session.sh [N=5]       selftest: bash tools/m9_session.sh selftest
# Session on g15.mp4 per run: launch with an emptied cache (strip is a miss), wait `strip_ms=`, drag both handles,
# click Export at EXPORT_X/EXPORT_Y (m4_export.sh), wait for the output file and `export_ms=`, then read VmHWM
# (peak RSS of the whole session, kB) from /proc/PID/status while the app is alive, kill it, delete the output.
# Baseline beside it: the T1.9 idle RSS (tools/m_size_mem.sh), labelled idle. /usr/bin/time -v is not used here.
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/m4_export.sh"
CD="$BVE_CACHE_DIR/blood-video-editor"; W9="$TMPDIR/w9"

m9_selftest() {
  local h; h=$(vm_kb $$ VmHWM); [ "${h:-0}" -gt 0 ] && echo "PASS VmHWM read from /proc: $h kB" || echo "FAIL VmHWM"
  printf '3\n1\n2\n' | stats "m9" kB | grep -q 'min=1 median=2 max=3' && echo "PASS stats" || echo "FAIL stats"
  [ "$EXPORT_X,$EXPORT_Y" = "1024,622" ] && echo "PASS export constants" || echo "FAIL export constants"
}

m9_run() { # prints the session VmHWM (kB); empty on failure
  local err="$TMPDIR/m9_err.txt" o="$W9/g15-trim.mp4" i v h
  rm -rf "$CD"/* "$W9"/*-trim*.mp4 "$W9"/*.part 2>/dev/null     # cache only under $BVE_CACHE_DIR
  drive_export "$W9/g15.mp4" 1000 2000 3000 "$err" || { win_close; return 1; }
  v=$(wait_for "$err" export_ms 30)
  for i in $(seq 1 40); do [ -f "$o" ] && break; sleep 0.05; done
  [ -f "$o" ] && [ -n "$v" ] && h=$(vm_kb "$WIN_PID" VmHWM)
  win_close; rm -f "$o"; echo "$h"
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  [ "$1" = selftest ] && { m9_selftest; exit $?; }
  N="${1:-5}"; need_n "$N" || exit 2; [ "$N" -ge 5 ] || { echo "N must be >= 5" >&2; exit 2; }; need_bin "$BIN" || exit 2
  mkdir -p "$W9"; cp "$TMPDIR/g15.mp4" "$W9/"; all=""
  for i in $(seq 1 "$N"); do
    h=$(m9_run); echo "run $i: session VmHWM=${h:-FAILED} kB"; [ -n "$h" ] && all="$all$h"$'\n'
  done
  printf '%s' "$all" | stats "M9 session peak RSS (VmHWM)" kB
  echo "baseline (idle, not a session peak; tools/m_size_mem.sh):"; nice -n 19 taskset -c 0-2,6-8 bash "$D/m_size_mem.sh" "$BIN" 5 | tail -2
  rm -rf "$W9"; echo "left: [$(pgrep -f '[s]cratch/tmp/bve')]"
fi
