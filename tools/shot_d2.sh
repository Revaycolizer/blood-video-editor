#!/bin/bash
# d2 timeline screenshots (UI-SAFE, tools/win_safe.sh only; window-only grabs, own PID): ready (handles and playhead
# dragged, In set with key I), exporting, locked (a drag attempted while exporting), loading (fresh cache, the strip's
# own ffmpeg child paused with SIGSTOP so the skeleton can be caught, then resumed).
# Usage: DISPLAY=:1 bash tools/shot_d2.sh      Needs scratch/tmp/bve (tools/ui-build.sh) and scratch/tmp/real.mp4 (1280x720, 12 s).
D="$(cd "$(dirname "$0")" && pwd)"; export TMPDIR="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"
export BVE_CACHE_DIR="$TMPDIR/cache_d2"; . "$D/m4_export.sh"
SH="$HOME/pipeline/blood-video-editor/shots"; ERR="$TMPDIR/d2_err.txt"; F="$TMPDIR/d2w"; HY=564; mkdir -p "$SH"
need_bin "$BIN" || exit 2; [ -f "$TMPDIR/real.mp4" ] || { echo "need $TMPDIR/real.mp4" >&2; exit 2; }
rm -rf "$F" "$BVE_CACHE_DIR"; mkdir -p "$F"; cp "$TMPDIR/real.mp4" "$F/real.mp4"
grab() { # name: window-only shot of the own window, retried while it still grabs black
  local i; for i in $(seq 1 30); do win_shot "$SH/d2-$1.png"
    [ "$(identify -format '%[fx:mean>0.02?1:0]' "$SH/d2-$1.png")" = 1 ] && break; sleep 0.5; done
  echo "$1: window ${WIN_W}x${WIN_H} shot $(identify -format '%wx%h' "$SH/d2-$1.png")"
}
open_clip() { : > "$ERR"; win_start bash -c 'exec env BVE_OPEN="$1" BVE_TIMING=1 "$0" 2>"$2"' "$BIN" "$1" "$ERR" || return 1; }

echo "== loading (fresh cache $BVE_CACHE_DIR; strip ffmpeg child paused)"
open_clip "$F/real.mp4" || exit 1
for i in $(seq 1 200); do k=$(pgrep -P "$WIN_PID" -x ffmpeg | head -1); [ -n "$k" ] && break; sleep 0.02; done
if [ -n "$k" ]; then kill -STOP "$k"; trap 'kill -CONT "$k" 2>/dev/null; win_close' EXIT INT TERM; echo "paused own child ffmpeg pid $k"; else echo "no strip ffmpeg seen"; fi
sleep 3; grab loading; [ -n "$k" ] && kill -CONT "$k"
wait_for "$ERR" strip_ms 30 >/dev/null; echo "strip_ms=$(grep -m1 '^strip_ms' "$ERR")"; sleep 1.5
echo "== ready: In by key I at the playhead (2.5 s), Out dragged to ~9 s, playhead dragged to ~6.5 s"
win_click $((68 + 217)) 580; sleep 0.8; win_key i; sleep 0.8          # playhead click at 2.5 s, then I
win_move 1104 $HY; sleep 0.3; win_drag 1104 $HY $((68 + 780 - 4)) $HY 14; sleep 1.0   # Out to 9.0 s
win_drag $((68 + 217 + 100)) 580 $((68 + 563)) 580 10; sleep 1.2     # playhead drag, from 2.5 s + 100 px to 6.5 s
grab ready; win_close
echo "== exporting (In 0.5 s, Out 11.8 s, re-encode) and locked (drag attempt while it runs)"
drive_export "$F/real.mp4" 500 11800 12000 "$ERR" || { win_close; exit 1; }
sleep 0.7; k=$(pgrep -P "$WIN_PID" -x ffmpeg | head -1); [ -n "$k" ] && { kill -STOP "$k"; trap 'kill -CONT "$k" 2>/dev/null; win_close' EXIT INT TERM; }   # hold the export at ~60% (own child; every exit path resumes it)
echo "export child $k paused"; grab exporting
win_drag $((68 + 217)) $HY $((68 + 400)) $HY 6; win_click 640 580; win_key i; sleep 0.5; grab locked
echo "export_ms lines so far: $(grep -c '^export_ms=' "$ERR")"
[ -n "$k" ] && kill -CONT "$k"; win_click "$CANCEL_X" "$CANCEL_Y"; sleep 1; win_close
rm -rf "$F" "$BVE_CACHE_DIR"; echo "left: [$(pgrep -x bve | tr '\n' ' ')]"
