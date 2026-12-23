#!/bin/bash
# g1 window shots (UI-SAFE, tools/win_safe.sh only; window-only grabs, own PID and own zenity child):
#  g1-failed-open: a clip is open (picked in the real zenity dialog), Open is pressed again and a TEXT file is picked
#                  (the path is typed into the own dialog window by id): the previous clip stays (preview, Export
#                  enabled) and the error is a status line.
#  g1-export-after-fail: Export clicked in that state; the file is saved (the old clip still exports).
#  g1-longname: a 96 character file name is cut by width in the header, Details, band and Export panel.
# Usage: DISPLAY=:1 bash tools/shot_g1.sh      Needs scratch/tmp/bve and scratch/tmp/real.mp4.
D="$(cd "$(dirname "$0")" && pwd)"; export TMPDIR="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"
export BVE_CACHE_DIR="$TMPDIR/cache_g1"; . "$D/m4_export.sh"; . "$D/shot_pick.sh"
SH="$HOME/pipeline/blood-video-editor/shots"; ERR="$TMPDIR/g1_err.txt"; F="$TMPDIR/g1w"; mkdir -p "$SH"
need_bin "$BIN" || exit 2; [ -f "$TMPDIR/real.mp4" ] || { echo "need $TMPDIR/real.mp4" >&2; exit 2; }
rm -rf "$F" "$BVE_CACHE_DIR"; mkdir -p "$F"; cp "$TMPDIR/real.mp4" "$F/real.mp4"; echo "not a video" > "$F/notes.txt"
LONG="a_very_long_holiday_recording_of_the_whole_family_trip_2026_final_cut_with_all_the_extras_v7.mp4"
grab() { local i; for i in $(seq 1 30); do win_shot "$SH/g1-$1.png"
    [ "$(identify -format '%[fx:mean>0.02?1:0]' "$SH/g1-$1.png")" = 1 ] && break; sleep 0.5; done
  echo "$1: window ${WIN_W}x${WIN_H} shot $(identify -format '%wx%h' "$SH/g1-$1.png")"; }
open_clip() { : > "$ERR"; win_start bash -c 'exec env BVE_OPEN="$1" BVE_TIMING=1 "$0" 2>"$2"' "$BIN" "$1" "$ERR"; }

echo "== open real.mp4 through the real dialog, then pick a text file"
: > "$ERR"; win_start bash -c 'exec env BVE_TIMING=1 "$0" 2>"$1"' "$BIN" "$ERR" || exit 1; sleep 3
pick "$F/real.mp4" || { win_close; exit 1; }; wait_for "$ERR" strip_ms 30 >/dev/null; sleep 1.5
pick "$F/notes.txt" || { win_close; exit 1; }
grab failed-open
echo "== Export in that state (the previous clip must still export)"
win_click "$EXPORT_X" "$EXPORT_Y"; v=$(wait_for "$ERR" export_ms 30); echo "export_ms=${v:-NONE}"; sleep 0.8
grab export-after-fail; win_close; ls "$F" | tr '\n' ' '; echo

echo "== long file name"
cp "$TMPDIR/real.mp4" "$F/$LONG"; open_clip "$F/$LONG" || exit 1; wait_for "$ERR" strip_ms 30 >/dev/null; sleep 1.5
grab longname; win_close; rm -rf "$F" "$BVE_CACHE_DIR"
echo "left: bve [$(pgrep -x bve | tr '\n' ' ')] ffmpeg [$(pgrep -x ffmpeg | tr '\n' ' ')] zenity [$(pgrep -x zenity | tr '\n' ' ')]"
