#!/bin/bash
# T6.4 final screenshot set (UI-SAFE, tools/win_safe.sh only): shots/final-f1.png .. final-f5.png from the release bve.
# Usage: DISPLAY=:1 bash tools/shot_all.sh        check only: bash tools/shot_all.sh check
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/win_safe.sh"
export TMPDIR="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"; export BVE_CACHE_DIR="$TMPDIR/cache_all"
BIN="$TMPDIR/bve"; SH="$HOME/pipeline/blood-video-editor/shots"; ERR="$TMPDIR/all_err.txt"; F="$TMPDIR/wall"

check() { # every final-f1..f5: exists, window sized (>= 900x600), not black, no two identical
  local i f rc=0 sums=""
  for i in 1 2 3 4 5; do f="$SH/final-f$i.png"
    if [ ! -f "$f" ]; then echo "FAIL final-f$i.png missing"; rc=1; continue; fi
    set -- $(identify -format '%w %h %[fx:mean>0.01?1:0]' "$f")
    if [ "$1" -ge 900 ] && [ "$2" -ge 600 ] && [ "$3" = 1 ]; then echo "PASS final-f$i.png ${1}x${2} drawn"; else echo "FAIL final-f$i.png ${1}x${2} black=$3"; rc=1; fi
    sums="$sums$(md5sum < "$f")"$'\n'
  done
  [ "$(printf '%s' "$sums" | wc -l)" = 5 ] && [ "$(printf '%s' "$sums" | sort | uniq -d | wc -l)" = 0 ] && echo "PASS five distinct images" || { echo "FAIL duplicate images"; rc=1; }
  return $rc
}
[ "$1" = check ] && { check; exit $?; }

drawn() { [ "$(identify -format '%[fx:mean>0.01?1:0]' "$1" 2>/dev/null)" = 1 ]; }
shot() { local i; for i in $(seq 1 30); do win_shot "$1"; drawn "$1" && return 0; sleep 0.5; done; return 1; }
wait_for() { local i v; for i in $(seq 1 $(($2 * 20))); do v=$(grep -m1 "^$1" "$ERR" 2>/dev/null); [ -n "$v" ] && return 0; sleep 0.05; done; return 1; }
open() { : > "$ERR"; win_start bash -c 'exec env BVE_OPEN="$1" BVE_TIMING=1 "$0" 2>"$2"' "$BIN" "$F/t.mp4" "$ERR" || exit 1; }
[ -x "$BIN" ] && [ -f "$TMPDIR/t.mp4" ] || { echo "need $BIN and $TMPDIR/t.mp4" >&2; exit 2; }
rm -rf "$BVE_CACHE_DIR" "$F"; mkdir -p "$F"; cp "$TMPDIR/t.mp4" "$F/"; rm -f "$SH"/final-f?.png; rc=0

echo "== f1 empty window with Open"; win_start env BVE_X=1 "$BIN" || exit 1; sleep 3; shot "$SH/final-f1.png"; win_close
echo "== f2 clip opened: info + strip"; open; wait_for strip_ms 20 || { echo "no strip_ms"; rc=1; }; sleep 1; shot "$SH/final-f2.png"; win_close

echo "== f3 trim drag, f4 export done"; open; wait_for strip_ms 20 || { echo "no strip_ms"; rc=1; }
Y=$((WIN_H - 132)); win_move 40 "$Y"; sleep 0.3; win_move 36 "$Y"; sleep 0.3
win_drag 36 "$Y" 436 "$Y" 40 & dp=$!; sleep 1.1; shot "$SH/final-f3.png"; wait "$dp"; sleep 0.8
win_move 1084 "$Y"; sleep 0.3; win_drag 1084 "$Y" 800 "$Y" 10; sleep 1; win_click 1024 622
wait_for export_ms 30 || { echo "no export_ms"; rc=1; }; sleep 1; shot "$SH/final-f4.png"; win_close
ls "$F" | tr '\n' ' '; echo; rm -rf "$F"

echo "== f5 fluid on"; mkdir -p "$F"; cp "$TMPDIR/t.mp4" "$F/"; open; wait_for strip_ms 20 || rc=1; sleep 2
win_click $((WIN_W - 135)) 44; sleep 3; shot "$SH/final-f5.png"; win_close
rm -rf "$F"; check || rc=1
echo "left: [$(pgrep -f '[s]cratch/tmp/bve')] rc=$rc"; exit $rc
