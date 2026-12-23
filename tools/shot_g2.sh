#!/bin/bash
# g2 window shot (UI-SAFE, tools/win_safe.sh only; window-only grab, own PID and own zenity child): a failed open keeps
# the previous clip. real.mp4 is opened through the real zenity dialog, then Open is pressed again and the 12-byte
# bad.mp4 is picked. Export is then clicked: the old clip must still export. Shots: shots/g2-before.png, g2-failed-open.png.
# Usage: DISPLAY=:1 bash tools/shot_g2.sh      Needs scratch/tmp/bve and scratch/tmp/real.mp4.
D="$(cd "$(dirname "$0")" && pwd)"; export TMPDIR="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"
export BVE_CACHE_DIR="$TMPDIR/cache_g2"; . "$D/m4_export.sh"; . "$D/shot_pick.sh"
SH="$HOME/pipeline/blood-video-editor/shots"; ERR="$TMPDIR/g2_err.txt"; F="$TMPDIR/g2w"; mkdir -p "$SH"
need_bin "$BIN" || exit 2; [ -f "$TMPDIR/real.mp4" ] || { echo "need $TMPDIR/real.mp4" >&2; exit 2; }
rm -rf "$F" "$BVE_CACHE_DIR"; mkdir -p "$F"; cp "$TMPDIR/real.mp4" "$F/real.mp4"; head -c 12 /dev/urandom > "$F/bad.mp4"
echo "bad.mp4 is $(stat -c %s "$F/bad.mp4") bytes"
: > "$ERR"; win_start bash -c 'exec env BVE_TIMING=1 "$0" 2>"$1"' "$BIN" "$ERR" || exit 1; sleep 3
pick "$F/real.mp4" || { win_close; exit 1; }; wait_for "$ERR" strip_ms 30 >/dev/null; sleep 1.5
win_shot "$SH/g2-before.png"; pick "$F/bad.mp4" || { win_close; exit 1; }; sleep 1
for i in $(seq 1 30); do win_shot "$SH/g2-failed-open.png"
  [ "$(identify -format '%[fx:mean>0.02?1:0]' "$SH/g2-failed-open.png")" = 1 ] && break; sleep 0.5; done
echo "shot $(identify -format '%wx%h' "$SH/g2-failed-open.png") window ${WIN_W}x${WIN_H}"
echo "== Export in that state"; win_click "$EXPORT_X" "$EXPORT_Y"; v=$(wait_for "$ERR" export_ms 30); echo "export_ms=${v:-NONE}"; sleep 0.8
win_close; ls "$F" | tr '\n' ' '; echo; rm -rf "$F" "$BVE_CACHE_DIR"
echo "left: bve [$(pgrep -x bve | tr '\n' ' ')] ffmpeg [$(pgrep -x ffmpeg | tr '\n' ' ')] zenity [$(pgrep -x zenity | tr '\n' ' ')]"
