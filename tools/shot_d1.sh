#!/bin/bash
# d1 window screenshots (UI-SAFE, tools/win_safe.sh only; window-only grabs): ready, exporting, done, failed, empty.
# Usage: DISPLAY=:1 bash tools/shot_d1.sh      Needs scratch/tmp/bve (tools/ui-build.sh) and scratch/tmp/real.mp4 (1280x720, 12 s).
# Works on a copy of real.mp4 in $TMPDIR/d1w (exports land next to the source); the read-only dir is restored at the end.
D="$(cd "$(dirname "$0")" && pwd)"; export TMPDIR="${TMPDIR:-$HOME/pipeline/blood-video-editor/scratch/tmp}"
export BVE_CACHE_DIR="$TMPDIR/cache_d1"; . "$D/m4_export.sh"
SH="$HOME/pipeline/blood-video-editor/shots"; ERR="$TMPDIR/d1_err.txt"; F="$TMPDIR/d1w"; mkdir -p "$SH"
need_bin "$BIN" || exit 2; [ -f "$TMPDIR/real.mp4" ] || { echo "need $TMPDIR/real.mp4" >&2; exit 2; }
rm -rf "$F"; mkdir -p "$F/a" "$F/ro" "$F/ok"; for d in a ro ok; do cp "$TMPDIR/real.mp4" "$F/$d/real.mp4"; done
grab() { # name: window-only shot of the own window, retried while it still grabs black
  local i; for i in $(seq 1 30); do win_shot "$SH/d1-$1.png"
    [ "$(identify -format '%[fx:mean>0.02?1:0]' "$SH/d1-$1.png")" = 1 ] && break; sleep 0.5; done
  echo "$1: window ${WIN_W}x${WIN_H} shot $(identify -format '%wx%h' "$SH/d1-$1.png")"
}
open_only() { : > "$ERR"; win_start bash -c 'exec env BVE_OPEN="$1" BVE_TIMING=1 "$0" 2>"$2"' "$BIN" "$1" "$ERR" || return 1
  [ -z "$2" ] || wait_for "$ERR" strip_ms 30 >/dev/null; }

echo "== ready"; open_only "$F/a/real.mp4" wait || exit 1; sleep 2; grab ready; win_close
echo "== exporting (In 3 s, Out 11 s, re-encode)"
drive_export "$F/a/real.mp4" 3000 11000 12000 "$ERR" || { win_close; exit 1; }
sleep 0.8; grab exporting;
echo "export_ms so far: $(grep -c '^export_ms=' "$ERR")"
win_click "$CANCEL_X" "$CANCEL_Y"; sleep 1; win_close
echo "== done"
drive_export "$F/ok/real.mp4" 3000 5000 12000 "$ERR" || { win_close; exit 1; }
wait_for "$ERR" export_ms 60 >/dev/null; sleep 1.5; grab done; win_close; ls "$F/ok" | tr '\n' ' '; echo
echo "== failed (read-only output dir)"
chmod 555 "$F/ro"
drive_export "$F/ro/real.mp4" 3000 11000 12000 "$ERR" || { win_close; chmod 755 "$F/ro"; exit 1; }
sleep 3; grab failed; win_close; chmod 755 "$F/ro"
echo "== empty"; : > "$ERR"; win_start env BVE_X=1 "$BIN" || exit 1; sleep 3; grab empty; win_close
rm -rf "$F"; echo "left: [$(pgrep -x bve | tr '\n' ' ')]"
