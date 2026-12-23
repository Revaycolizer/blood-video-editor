#!/bin/bash
# first_frame_ms: the app's own clock from run_app start to the first drawn frame (BVE_TIMING=1; it is printed on STDOUT, the others on stderr).
# Usage: DISPLAY=:1 bash tools/m_first.sh BIN [CLIP] [RUNS=5]. Without CLIP the window opens empty; with CLIP the open is queued (BVE_OPEN).
# UI-SAFE: window only via tools/win_safe.sh, own PID, closed after each run.
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/win_safe.sh"; . "$D/m_common.sh"
BIN="$1"; CLIP="$2"; N="${3:-5}"; ERR="$TMPDIR/mf_err.txt"
need_bin "$BIN" && need_n "$N" || { echo "usage: m_first.sh BIN [CLIP] [RUNS]" >&2; exit 2; }
all=""
for i in $(seq 1 "$N"); do
  : > "$ERR"
  win_start bash -c 'exec env BVE_OPEN="$1" BVE_TIMING=1 "$0" >"$2" 2>&1' "$BIN" "$CLIP" "$ERR" || { win_close; echo "run $i: no window"; continue; }
  for j in $(seq 1 100); do grep -q '^first_frame_ms=' "$ERR" && break; sleep 0.05; done
  v=$(sed -n 's/^first_frame_ms=//p' "$ERR" | head -1); win_close; sleep 0.5
  echo "run $i: first_frame_ms=${v:-NONE}"; all="$all$v"$'\n'
done
printf '%s' "$all" | grep . | stats "first_frame_ms $([ -n "$CLIP" ] && basename "$CLIP" || echo empty)" ms
