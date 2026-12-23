#!/bin/bash
# F4 window screenshots (UI-SAFE, tools/win_safe.sh only): ready, exporting (+ a second shot 1 s later), done, failed.
# Usage: DISPLAY=:1 bash tools/shot_f4.sh     Needs scratch/tmp/bve, t.mp4, g15.mp4, huge.mp4 (tools/mkclip.sh).
# The read-only output directory lives inside $TMPDIR/w4s only and is restored (chmod 755) before the script ends.
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/m4_export.sh"
SH="$HOME/pipeline/blood-video-editor/shots"; ERR="$TMPDIR/f4_err.txt"; F="$TMPDIR/w4s"; mkdir -p "$SH"
for c in t g15 huge; do [ -f "$TMPDIR/$c.mp4" ] || { echo "need $TMPDIR/$c.mp4" >&2; exit 2; }; done
need_bin "$BIN" || exit 2
rm -rf "$F"; mkdir -p "$F/a" "$F/ro" "$F/ok"; cp "$TMPDIR/huge.mp4" "$F/a/"; cp "$TMPDIR/g15.mp4" "$F/ro/"; cp "$TMPDIR/t.mp4" "$F/ok/"
sz() { echo "$1 $(identify -format '%wx%h' "$1")"; }
band() { convert "$1" -crop "${WIN_W}x$((WIN_H - 150))+0+0" +repage "$2"; }   # everything above the footer: fluid, still, strip

echo "== ready (fluid on)"
win_start env BVE_OPEN="$F/a/huge.mp4" BVE_TIMING=1 "$BIN" || exit 1
sleep 9; win_shot "$SH/f4-ready.png"; sz "$SH/f4-ready.png"; win_close

echo "== exporting (huge.mp4, re-encode)"
drive_export "$F/a/huge.mp4" 2000 800000 900000 "$ERR" || { win_close; exit 1; }
sleep 0.3; win_key Tab; sleep 0.7; win_shot "$SH/f4-exporting.png"; sleep 1; win_shot "$SH/f4-exporting2.png"   # Tab: F5, the ring goes to Cancel
sz "$SH/f4-exporting.png"; sz "$SH/f4-exporting2.png"
for f in exporting exporting2; do echo "ring in f4-$f: $(convert "$SH/f4-$f.png" -fuzz 3% -fill black +opaque "#93baed" -trim -format "%wx%h%O" info:) (Cancel 88x36 plus 4: 96x44)"; done
band "$SH/f4-exporting.png" "$TMPDIR/f4_b1.png"; band "$SH/f4-exporting2.png" "$TMPDIR/f4_b2.png"
echo "fluid region (above footer) differing pixels 1 s apart: AE=$(compare -metric AE "$TMPDIR/f4_b1.png" "$TMPDIR/f4_b2.png" null: 2>&1)"
echo "export_ms lines so far: $(grep -c '^export_ms=' "$ERR")"
win_click "$CANCEL_X" "$EXPORT_Y"; sleep 1; win_close

echo "== done (t.mp4 re-encode, short)"
drive_export "$F/ok/t.mp4" 500 2500 3000 "$ERR" || { win_close; exit 1; }
wait_for "$ERR" export_ms 30; sleep 1; win_shot "$SH/f4-done.png"; sz "$SH/f4-done.png"; win_close
ls "$F/ok" | tr '\n' ' '; echo

echo "== failed (read-only output dir, inside TMPDIR)"
chmod 555 "$F/ro"
drive_export "$F/ro/g15.mp4" 1000 2000 3000 "$ERR" || { win_close; chmod 755 "$F/ro"; exit 1; }
sleep 3; win_shot "$SH/f4-failed.png"; sz "$SH/f4-failed.png"; win_close
chmod 755 "$F/ro"; stat -c 'ro dir mode after restore: %a' "$F/ro"
echo "export_ms lines in failed run: $(grep -c '^export_ms=' "$ERR")"
echo "== failed part way (F10): the window's own ffmpeg child is stopped mid-export"
drive_export "$F/a/huge.mp4" 2000 800000 900000 "$ERR" || { win_close; exit 1; }
sleep 2; echo "own ffmpeg children: $(pgrep -c -P "$WIN_PID" -x ffmpeg)"; pkill -P "$WIN_PID" -x ffmpeg
sleep 3; win_shot "$SH/f4-failed-mid.png"; sz "$SH/f4-failed-mid.png"; win_close
rm -rf "$F" "$TMPDIR"/f4_b?.png
echo "left: [$(pgrep -f '[s]cratch/tmp/bve')]"
