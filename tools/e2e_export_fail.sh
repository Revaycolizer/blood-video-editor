#!/bin/bash
# Failure E2E with the real app and real ffmpeg (UI-SAFE: windows only via tools/win_safe.sh):
#  1 read-only output directory   2 collision: t-trim.mp4 exists, expect t-trim-2.mp4 and t-trim.mp4 untouched
#  3 cancel mid-run (huge.mp4, 900 s)   4 source sha256 unchanged in all.
# Usage: DISPLAY=:1 bash tools/e2e_export_fail.sh      (clips from tools/mkclip.sh; huge.mp4 is the long scratch clip)
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/m4_export.sh"
SH="$HOME/pipeline/blood-video-editor/shots"; ERR="$TMPDIR/e2e_err.txt"; F="$TMPDIR/w4f"; FAILS=0
sha() { sha256sum "$1" | cut -d' ' -f1; }
ok() { if [ "$1" = 0 ]; then echo "PASS $2"; else echo "FAIL $2"; FAILS=$((FAILS + 1)); fi; }
left() { ls "$1"/*-trim* "$1"/*.part 2>/dev/null | tr '\n' ' '; }

rm -rf "$F"; mkdir -p "$F/ro" "$F/col" "$F/can"
cp "$TMPDIR/g15.mp4" "$F/ro/"; cp "$TMPDIR/t.mp4" "$F/col/"; cp "$TMPDIR/huge.mp4" "$F/can/"
echo "== 1 read-only output directory"
S1=$(sha "$F/ro/g15.mp4"); chmod 555 "$F/ro"
drive_export "$F/ro/g15.mp4" 1000 2000 3000 "$ERR"; sleep 3; win_shot "$SH/t46-fail-readonly.png"
echo "export_ms lines: [$(grep -c '^export_ms=' "$ERR")]"; win_close; chmod 755 "$F/ro"
echo "dir after: [$(left "$F/ro")] (empty = nothing written)"
[ -z "$(left "$F/ro")" ] && [ "$(grep -c '^export_ms=' "$ERR")" = 0 ] && ok 0 "no output, no .part, no success" || ok 1 "read-only"
[ "$S1" = "$(sha "$F/ro/g15.mp4")" ]; ok $? "source hash unchanged (ro)"; echo "sha256 $S1 -> $(sha "$F/ro/g15.mp4")"
echo "== 2 collision with an existing t-trim.mp4"
printf 'owner file, must stay byte-identical\n' > "$F/col/t-trim.mp4"; S2=$(sha "$F/col/t.mp4"); C0=$(sha "$F/col/t-trim.mp4")
drive_export "$F/col/t.mp4" 500 2500 3000 "$ERR"; wait_for "$ERR" export_ms 30; win_shot "$SH/t46-collision.png"; win_close
ls -la "$F/col" | sed 1d | awk '{print "   "$5, $9}'
[ "$C0" = "$(sha "$F/col/t-trim.mp4")" ]; ok $? "t-trim.mp4 hash unchanged: $C0"
[ -f "$F/col/t-trim-2.mp4" ] && [ "$(dur_ms "$F/col/t-trim-2.mp4")" -gt 1900 ]; ok $? "t-trim-2.mp4 written, $(dur_ms "$F/col/t-trim-2.mp4") ms"
[ "$S2" = "$(sha "$F/col/t.mp4")" ]; ok $? "source hash unchanged (collision)"; echo "sha256 $S2 -> $(sha "$F/col/t.mp4")"
echo "== 3 cancel mid-run (huge.mp4)"
S3=$(sha "$F/can/huge.mp4")
drive_export "$F/can/huge.mp4" 2000 800000 900000 "$ERR"   # In off a keyframe: re-encode, runs for seconds
for i in $(seq 1 100); do ls "$F"/can/*.part >/dev/null 2>&1 && break; sleep 0.05; done; sleep 0.5
echo "mid-run: files=[$(left "$F/can")] children of app=[$(pgrep -P "$WIN_PID" | tr '\n' ' ')]"; win_shot "$SH/t46-cancel-run.png"
[ -n "$(ls "$F"/can/*.part 2>/dev/null)" ]; ok $? "a .part exists while running"
win_click "$CANCEL_X" "$CANCEL_Y"; sleep 1.5; win_shot "$SH/t46-cancel-after.png"
echo "after cancel: files=[$(left "$F/can")] children of app=[$(pgrep -P "$WIN_PID" | tr '\n' ' ')] export_ms lines=$(grep -c '^export_ms=' "$ERR")"
[ -z "$(left "$F/can")" ] && [ -z "$(pgrep -P "$WIN_PID")" ] && [ "$(grep -c '^export_ms=' "$ERR")" = 0 ]; ok $? "cancel: no output, no .part, child gone"
win_close; [ "$S3" = "$(sha "$F/can/huge.mp4")" ]; ok $? "source hash unchanged (cancel)"; echo "sha256 $S3 -> $(sha "$F/can/huge.mp4")"
rm -rf "$F"; echo "left: [$(pgrep -f '[s]cratch/tmp/bve')]  failures=$FAILS"; exit "$FAILS"
