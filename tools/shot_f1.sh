#!/bin/bash
# f1 window shots (UI-SAFE, tools/win_safe.sh only): first-paint, normal, exporting, failed, empty -> shots/f1-*.png.
# Usage: DISPLAY=:1 bash tools/shot_f1.sh     Needs scratch/tmp/bve (tools/ui-build.sh) and scratch/tmp/real.mp4 (1280x720, 12 s).
# The read-only output dir lives inside $TMPDIR/f1w only and is restored (chmod 755) before the script ends.
D="$(cd "$(dirname "$0")" && pwd)"; export TMPDIR="$HOME/pipeline/blood-video-editor/scratch/tmp"
. "$D/m4_export.sh"
SH="$HOME/pipeline/blood-video-editor/shots"; ERR="$TMPDIR/f1_err.txt"; F="$TMPDIR/f1w"; mkdir -p "$SH"
for c in real huge; do [ -f "$TMPDIR/$c.mp4" ] || { echo "need $TMPDIR/$c.mp4" >&2; exit 2; }; done
need_bin "$BIN" || exit 2
rm -rf "$F" "$TMPDIR/cache_f1"; mkdir -p "$F/a" "$F/ro"; cp "$TMPDIR/real.mp4" "$F/a/"; cp "$TMPDIR/real.mp4" "$F/ro/"; cp "$TMPDIR/huge.mp4" "$F/a/"
export BVE_CACHE_DIR="$TMPDIR/cache_f1"
# grab NAME: window-only shot, retried while the window is still black
grab() { local i; for i in $(seq 1 30); do win_shot "$SH/f1-$1.png"; [ "$(identify -format '%[fx:mean>0.02?1:0]' "$SH/f1-$1.png")" = 1 ] && break; sleep 0.5; done
  echo "f1-$1 $(identify -format '%wx%h' "$SH/f1-$1.png") window ${WIN_W}x${WIN_H}"; }
open_clip() { : > "$ERR"; win_start bash -c 'exec env BVE_OPEN="$1" BVE_TIMING=1 "$0" 2>"$2"' "$BIN" "$1" "$ERR" || return 1
  wait_for "$ERR" strip_ms 30 >/dev/null; sleep 1.5; }

echo "== first-paint (full range: handles at both clip edges)"
open_clip "$F/a/real.mp4" || exit 1; grab first-paint; win_close

echo "== normal (In 3 s, Out 9 s, playhead 6 s on the 00:06 label)"
rm -rf "$BVE_CACHE_DIR"; open_clip "$F/a/real.mp4" || exit 1
win_move 72 564; sleep .3; win_move 68 564; sleep .3; win_drag 68 564 328 564 10; sleep .8
win_move 1104 564; sleep .3; win_drag 1104 564 848 564 10; sleep 1; win_click 588 500; sleep 1; grab normal; win_close

echo "== exporting (huge.mp4, re-encode, In 2 s, Out 800 s of 900 s: still running at the shot)"
drive_export "$F/a/huge.mp4" 2000 800000 900000 "$ERR" || { win_close; exit 1; }
sleep 2.5; grab exporting; win_click "$CANCEL_X" "$CANCEL_Y"; sleep 1; win_close

echo "== failed (read-only output dir inside TMPDIR)"
chmod 555 "$F/ro"
drive_export "$F/ro/real.mp4" 1000 11000 12000 "$ERR" || { win_close; chmod 755 "$F/ro"; exit 1; }
sleep 3; grab failed; win_close; chmod 755 "$F/ro"; stat -c 'ro dir mode after restore: %a' "$F/ro"

echo "== empty"
win_start env BVE_X=1 "$BIN" || exit 1; sleep 3; grab empty; win_close
rm -rf "$F"
echo "left: bve [$(pgrep -x bve | tr '\n' ' ')] ffmpeg [$(pgrep -x ffmpeg | tr '\n' ' ')]"
