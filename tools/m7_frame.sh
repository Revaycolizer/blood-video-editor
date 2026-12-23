#!/bin/bash
# M6 on + M7: fluid effect on, BVE_TIMING=1. Per session (own window, tools/win_safe.sh): 3 s quiet, CPU ticks over 5 s
# (M6 on, % of one core), then the first FRAMES frame_us lines (M7b, whole Draw arm in us, budget <= 16000 us; GPU time is async, not seen) and the Tick gaps (M7a, <= 40 ms).
# Usage: DISPLAY=:1 bash tools/m7_frame.sh BIN [SESSIONS=5] [FRAMES=300]. Needs scratch/tmp/t.mp4 (tools/mkclip.sh).
D="$(cd "$(dirname "$0")" && pwd)"
. "$D/win_safe.sh"; . "$D/m_common.sh"
BIN="$1"; N="${2:-5}"; FR="${3:-300}"; CLIP="$TMPDIR/t.mp4"
need_bin "$BIN" && need_n "$N" && need_n "$FR" && [ -f "$CLIP" ] || { echo "usage: m7_frame.sh BIN [SESSIONS] [FRAMES] (needs $CLIP)" >&2; exit 2; }
hz=$(getconf CLK_TCK); L="$TMPDIR/m7.err"; cpu=""; med=""; gap=""; frm=""
for i in $(seq 1 "$N"); do
  win_start env BVE_OPEN="$CLIP" BVE_TIMING=1 sh -c 'exec "$0" 2>"$1"' "$BIN" "$L" || { win_close; exit 1; }
  sleep 2; win_key f                          # Ambient on (key F, ui/view_fluid_switch.blood)
  sleep 3; a=$(cpu_ticks "$WIN_PID"); sleep 5; b=$(cpu_ticks "$WIN_PID")
  for _ in $(seq 1 120); do [ "$(grep -c '^frame_us=' "$L")" -ge "$FR" ] && break; sleep 0.5; done
  win_close
  t=$((b - a)); pct=$(awk -v t=$t -v h=$hz 'BEGIN{printf "%.2f", t*100/h/5}')
  nf=$(grep -c '^frame_us=' "$L"); ng=$(grep -c '^tick_ms=' "$L")
  echo "session $i: $t ticks/5s = ${pct} % of one core, frame_us lines=$nf, tick_ms lines=$ng"
  s=$(grep '^frame_us=' "$L" | head -n "$FR" | cut -d= -f2 | stats "  M7b frame_us s$i" us); echo "$s"
  g=$(grep '^tick_ms=' "$L" | tail -n +2 | head -n "$FR" | cut -d= -f2 | stats "  M7a tick_ms  s$i" ms); echo "$g"
  cpu="$cpu$pct"$'\n'
  med="$med$(echo "$s" | sed 's/.*median=\([^ ]*\).*/\1/')"$'\n'
  gap="$gap$(echo "$g" | sed 's/.*median=\([^ ]*\).*/\1/')"$'\n'
  frm="$frm$(grep '^frame_us=' "$L" | head -n "$FR" | cut -d= -f2)"$'\n'
done
printf '%s' "$cpu" | stats "M6 on, % of one core, per session" pct
printf '%s' "$gap" | stats "M7a median tick gap, per session (budget <= 40)" ms
printf '%s' "$frm" | grep . | stats "M7b frame_us, all frames pooled (budget <= 16000)" us
printf '%s' "$med" | stats "M7b median frame_us, per session" us
echo "left: [$(pgrep -x "$(basename "$BIN")")]"
