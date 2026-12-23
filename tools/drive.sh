#!/bin/bash
# One real trim drag (UI-SAFE: the window is started and driven only through tools/win_safe.sh).
# Usage: DISPLAY=:1 bash tools/drive.sh BIN CLIP ERRFILE [X0=36] [STEPS=20] [DX=10]
# Presses the In handle at window x X0 (track left edge is 68), moves +DX px STEPS times, releases.
# A point outside the own geometry is refused by win_drag (rc 2) and win_close runs on exit.
# stderr of the app (BVE_TIMING=1: `scrub_ms=` lines) goes to ERRFILE. Prints "drag rc=<n> steps=<n>".
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/win_safe.sh"
export TMPDIR="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"
export BVE_CACHE_DIR="${BVE_CACHE_DIR:-$TMPDIR/cache}"
BIN="$1"; CLIP="$2"; ERR="$3"; X0="${4:-68}"; N="${5:-20}"; DX="${6:-10}"
[ -x "$BIN" ] && [ -f "$CLIP" ] && [ -n "$ERR" ] || { echo "usage: drive.sh BIN CLIP ERRFILE [X0] [STEPS] [DX]" >&2; exit 2; }
: > "$ERR"
win_start bash -c 'exec env BVE_OPEN="$1" BVE_TIMING=1 "$0" 2>"$2"' "$BIN" "$CLIP" "$ERR" || exit 1
sleep 4                                   # probe and strip settle before the press
Y=564                                      # the handle row: window y 456 + 29 + 43 + 36 (timeline zone, d2 layout)
win_move $((X0 + 3)) "$Y"; sleep 0.3; win_move "$X0" "$Y"; sleep 0.3   # hover first (without it 2 of 6 drags fired no frame)
win_drag "$X0" "$Y" $((X0 + N * DX)) "$Y" "$N"; rc=$?
sleep 1.2                                 # the last frame job answers
echo "drag rc=$rc steps=$N dx=$DX window=${WIN_W}x${WIN_H}"
win_close
echo "left: [$(pgrep -f '[s]cratch/tmp/bve')]"
exit "$rc"
