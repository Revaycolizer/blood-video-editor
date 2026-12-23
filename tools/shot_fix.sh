#!/bin/bash
# fix-* window shots (UI-SAFE, tools/win_safe.sh only): normal, mid-drag, exporting, done -> shots/fix-*.png.
# Usage: DISPLAY=:1 bash tools/shot_fix.sh   Needs scratch/tmp/bve (tools/ui-build.sh) and scratch/tmp/real.mp4 + huge.mp4.
# Layout at 1120x680 (ROW_H 356, TL_H 272): the handle row is window y 512, the ruler y 448, Cancel at y 377.
D="$(cd "$(dirname "$0")" && pwd)"; export TMPDIR="$HOME/pipeline/blood-video-editor/scratch/tmp"
. "$D/m4_export.sh"
SH="$HOME/pipeline/blood-video-editor/shots"; ERR="$TMPDIR/fix_err.txt"; F="$TMPDIR/fixw"; mkdir -p "$SH"
CANCEL_X=996; CANCEL_Y=377; HY=512
for c in real huge; do [ -f "$TMPDIR/$c.mp4" ] || { echo "need $TMPDIR/$c.mp4" >&2; exit 2; }; done
need_bin "$BIN" || exit 2
rm -rf "$F" "$TMPDIR/cache_fix"; mkdir -p "$F/a"; cp "$TMPDIR/real.mp4" "$TMPDIR/huge.mp4" "$F/a/"
export BVE_CACHE_DIR="$TMPDIR/cache_fix"
grab() { local i; for i in $(seq 1 30); do win_shot "$SH/fix-$1.png"; [ "$(identify -format '%[fx:mean>0.02?1:0]' "$SH/fix-$1.png")" = 1 ] && break; sleep 0.5; done
  echo "fix-$1 $(identify -format '%wx%h' "$SH/fix-$1.png") window ${WIN_W}x${WIN_H}"; }
open_clip() { : > "$ERR"; win_start bash -c 'exec env BVE_OPEN="$1" BVE_TIMING=1 "$0" 2>"$2"' "$BIN" "$1" "$ERR" || return 1
  wait_for "$ERR" strip_ms 30 >/dev/null; sleep 1.5; }
trim_clip() { win_move 72 $HY; sleep .3; win_move 68 $HY; sleep .3; win_drag 68 $HY 328 $HY 10; sleep .8
  win_move 1104 $HY; sleep .3; win_drag 1104 $HY 848 $HY 10; sleep 1; }

echo "== normal (In 3 s, Out 9 s, playhead 6 s)"
open_clip "$F/a/real.mp4" || exit 1; trim_clip; win_click 588 448; sleep 1; grab normal; win_close

echo "== mid-drag (Out handle held, pointer moved from 9 s to 10 s, button still down)"
open_clip "$F/a/real.mp4" || exit 1; trim_clip
win_move 856 $HY; sleep .3; DISPLAY="$WIN_DISPLAY" xdotool mousedown 1
for x in 870 890 910 935; do win_move $x $HY; sleep .1; done; sleep .6; grab mid-drag
DISPLAY="$WIN_DISPLAY" xdotool mouseup 1; sleep .5; win_close

echo "== exporting (huge.mp4, re-encode, In 2 s, Out 800 s of 900 s)"
drive_export "$F/a/huge.mp4" 2000 800000 900000 "$ERR" || { win_close; exit 1; }
sleep 2.5; grab exporting; win_click "$CANCEL_X" "$CANCEL_Y"; sleep 1; win_close

echo "== done (real.mp4 copy export)"
drive_export "$F/a/real.mp4" 3000 9000 12000 "$ERR" || { win_close; exit 1; }
wait_for "$ERR" export_ms 40 >/dev/null; sleep 1.5; grab done; win_close
rm -rf "$F"
echo "left: bve [$(pgrep -x bve | tr '\n' ' ')] ffmpeg [$(pgrep -x ffmpeg | tr '\n' ' ')]"
