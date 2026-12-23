#!/bin/bash
# F3 window screenshots (UI-SAFE, tools/win_safe.sh only): handles at rest, mid-drag (chip + still), clamped at
# MIN_SPAN, keyboard focus on a handle. Usage: DISPLAY=:1 bash tools/shot_f3.sh [TABS=3]
# Needs scratch/tmp/bve (tools/ui-build.sh) and scratch/tmp/t.mp4 (tools/mkclip.sh).
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/win_safe.sh"
export TMPDIR="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"
export BVE_CACHE_DIR="$TMPDIR/cache_f3"
BIN="$TMPDIR/bve"; SH="$HOME/pipeline/blood-video-editor/shots"; mkdir -p "$SH"; TABS="${1:-3}"
[ -x "$BIN" ] && [ -f "$TMPDIR/t.mp4" ] || { echo "need $BIN and $TMPDIR/t.mp4" >&2; exit 2; }

run() { # one fresh window per scene; $@ is the scene function
  win_start env BVE_OPEN="$TMPDIR/t.mp4" "$BIN" || exit 1
  sleep 4; Y=$((WIN_H - 132))
  win_move 40 "$Y"; sleep 0.3; win_move 36 "$Y"; sleep 0.3          # hover first, as tools/drive.sh
  "$@"; echo "$SH/f3-$NAME.png $(identify -format '%wx%h' "$SH/f3-$NAME.png")"
  win_close
}
rest() { NAME=rest; win_shot "$SH/f3-rest.png"; }
mid() {                                       # drag In +400 px in 40 steps (2 s); shoot half way
  NAME=drag; win_drag 36 "$Y" 436 "$Y" 40 & local d=$!
  sleep 1.1; win_shot "$SH/f3-drag.png"; wait "$d"; sleep 0.8
}
clamp() {                                     # In stays at 0; Out dragged left across it: clamped at MIN_SPAN
  NAME=clamp; win_drag 1084 "$Y" 40 "$Y" 30; sleep 1.5; win_shot "$SH/f3-clamp.png"
}
focus() {                                     # Tab to a handle, nudge so the focused handle is visible apart
  NAME=focus; local i
  for i in $(seq 1 "$TABS"); do win_key Tab; sleep 0.2; done
  win_key shift+Right; sleep 1.2; win_shot "$SH/f3-focus.png"
}
run rest; run mid; run clamp; run focus
echo "left: [$(pgrep -f '[s]cratch/tmp/bve')]"
