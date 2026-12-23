#!/bin/bash
# M4 export time (copy vs re-encode) and M5 output duration (ffprobe). UI-SAFE: windows only via tools/win_safe.sh.
# Usage: DISPLAY=:1 bash tools/m4_export.sh [RUNS=5]  (M4_REAL=1 adds, only skips tiny: real.mp4 cases)  selftest: bash tools/m4_export.sh selftest
# Per run: launch BIN, wait `strip_ms=`, drag In and Out, click Export, wait `export_ms=`, ffprobe the output, delete it.
# Other scripts source this file for drive_export / wait_export (main only runs when executed).
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/win_safe.sh"; . "$D/m_common.sh"
EXPORT_X=1054; EXPORT_Y=20; CANCEL_X=996; CANCEL_Y=377   # window 1120x680: header Export centre; Cancel in the Export panel (d1 shell)
BIN="${BIN:-$TMPDIR/bve}"; W="$TMPDIR/w4"

# wait_for FILE REGEX SECONDS: prints the first matching line's value after `=`, empty on timeout
wait_for() {
  local i v; for i in $(seq 1 $(($3 * 20))); do
    v=$(grep -m1 "^$2" "$1" 2>/dev/null); [ -n "$v" ] && { echo "${v#*=}"; return 0; }; sleep 0.05
  done; return 1
}

# drive_export CLIP IN_MS OUT_MS DUR_MS ERRFILE: opens the window, trims by two drags, clicks Export. Window stays open.
drive_export() {
  local clip=$1 in=$2 out=$3 dur=$4 err=$5 y xi xo
  : > "$err"
  win_start bash -c 'exec env BVE_OPEN="$1" BVE_TIMING=1 "$0" 2>"$2"' "$BIN" "$clip" "$err" || return 1
  wait_for "$err" strip_ms 20 >/dev/null || { echo "no strip_ms" >&2; return 1; }
  y=${HANDLE_Y:-512}; xi=$((68 + (in * 1040 + dur - 1) / dur)); xo=$((68 + out * 1040 / dur))   # handle row y; the track is window x 68 to 1108
  win_move 72 "$y"; sleep 0.3; win_move 68 "$y"; sleep 0.3
  [ "$in" -gt 0 ] && { win_drag 68 "$y" "$xi" "$y" 10; sleep 0.8; }
  [ "$out" -lt "$dur" ] && { win_move 1104 "$y"; sleep 0.3; win_drag 1104 "$y" $((xo - 4)) "$y" 10; sleep 1.0; }
  win_click "$EXPORT_X" "$EXPORT_Y"; T_CLICK=$WIN_T_CLICK   # the external clock starts at the click itself
}

# wait_file FILE T0_NS: ms from T0 (date +%s%N) until FILE exists (poll 5 ms, 30 s cap); empty on timeout. The external clock.
wait_file() {
  local i; for i in $(seq 1 6000); do
    [ -f "$1" ] && { echo $(( ($(date +%s%N) - $2) / 1000000 )); return 0; }; sleep 0.005
  done; return 1
}
# dur_ms FILE: ffprobe duration in ms
dur_ms() { ffprobe -v error -show_entries format=duration -of csv=p=0 "$1" | awk '{printf "%d", $1 * 1000 + 0.5}'; }

m4_selftest() {
  local f="$TMPDIR/m4_self.log" v; printf 'strip_ms=5\nexport_ms=111 mode=copy\n' > "$f"
  v=$(wait_for "$f" export_ms 1); [ "$v" = "111 mode=copy" ] && echo "PASS wait_for: $v" || echo "FAIL wait_for: '$v'"
  wait_for "$f" nothere 1 >/dev/null && echo "FAIL wait_for timeout" || echo "PASS wait_for times out"
  v=$(dur_ms "$TMPDIR/t.mp4"); [ "$v" -gt 2900 ] && [ "$v" -lt 3200 ] && echo "PASS dur_ms t.mp4=$v" || echo "FAIL dur_ms '$v'"
  [ "$EXPORT_X" = 1054 ] && [ "$EXPORT_Y" = 20 ] && echo "PASS export point $EXPORT_X,$EXPORT_Y" || echo "FAIL export point"
  rm -f "$f"
}

m4_case() { # NAME CLIP IN OUT RUNS [CLIP_MS=3000]: one block of runs on a copy of the clip in $W
  local name=$1 clip=$2 in=$3 out=$4 n=$5 i ms mode d ext exts="" err="$TMPDIR/m4_err.txt" src="$W/$2" o="$W/${2%.mp4}-trim.mp4" times="" sum cms=${6:-3000}
  sum=$(sha256sum "$src" | cut -d' ' -f1)
  for i in $(seq 1 "$n"); do
    rm -f "$W"/*-trim*.mp4 "$W"/*.part
    drive_export "$src" "$in" "$out" "$cms" "$err" || { win_close; echo "run $i drive failed"; continue; }
    ext=$(wait_file "$o" "$T_CLICK"); v=$(wait_for "$err" export_ms 30); win_close
    ms=${v%% *}; mode=${v#* }; d=$(dur_ms "$o" 2>/dev/null)
    echo "$name run $i: export_ms=$ms $mode ext_ms=${ext:-none} output=${d:-none} ms span=$((out - in)) ms"; [ -n "$ext" ] && exts="$exts$ext"$'\n'
    [ -n "$ms" ] && times="$times$ms"$'\n'; rm -f "$o"
  done
  [ "$sum" = "$(sha256sum "$src" | cut -d' ' -f1)" ] && echo "$name source hash unchanged" || echo "$name SOURCE CHANGED"
  printf '%s' "$times" | stats "M4 $name export_ms" ms; printf '%s' "$exts" | stats "M4 $name ext click-to-file ms" ms
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  [ "$1" = selftest ] && { m4_selftest; exit $?; }
  N="${1:-5}"; need_n "$N" || exit 2; need_bin "$BIN" || exit 2
  mkdir -p "$W"; cp "$TMPDIR/g15.mp4" "$TMPDIR/t.mp4" "$W/"
  [ "$M4_REAL" = only ] || { m4_case copy g15.mp4 1000 2000 "$N"; m4_case reencode t.mp4 500 2500 "$N"; }
  [ -n "$M4_REAL" ] && { cp "$TMPDIR/real.mp4" "$W/"; m4_case real-copy real.mp4 0 6000 "$N" 12000; m4_case real-reenc real.mp4 3000 9000 "$N" 12000; }
  echo "left: [$(pgrep -x bve | tr '\n' ' ')]"
fi
