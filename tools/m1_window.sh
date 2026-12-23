#!/bin/bash
# M1: time from launch to first own window. Usage: DISPLAY=:1 bash tools/m1_window.sh BIN [RUNS=7]
# Run 1 is labelled cold (first launch of this script, page cache as the box left it); the rest warm.
# win_start polls every 0.1 s, so each sample has about 0.1 s granularity plus the window-lookup cost.
D="$(cd "$(dirname "$0")" && pwd)"
. "$D/win_safe.sh"; . "$D/m_common.sh"
BIN="$1"; N="${2:-7}"
need_bin "$BIN" && need_n "$N" || { echo "usage: m1_window.sh BIN [RUNS]" >&2; exit 2; }
all=""; warm=""
for i in $(seq 1 "$N"); do
  t0=$(now_ms)
  win_start "$BIN" || { echo "run $i: no window" >&2; win_close; exit 1; }
  ms=$(( $(now_ms) - t0 ))
  echo "run $i ($([ "$i" = 1 ] && echo cold || echo warm)): ${ms} ms window ${WIN_W}x${WIN_H}"
  win_close; sleep 1
  all="$all$ms"$'\n'; [ "$i" -gt 1 ] && warm="$warm$ms"$'\n'
done
printf '%s' "$all" | stats "M1 all" ms
[ "$N" -gt 1 ] && printf '%s' "$warm" | stats "M1 warm" ms
exit 0
