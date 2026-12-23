#!/bin/bash
# T6.3 final measurement: M1..M12 in sequence, one heavy process at a time, release bve only (UI-SAFE: every window
# is opened and closed by the m*.sh scripts through tools/win_safe.sh).
# Usage: DISPLAY=:1 bash tools/measure.sh [N=5] > $TMPDIR/measure.log        Self-test: bash tools/measure.sh selftest
# BIN (default $TMPDIR/bve) is built by tools/ui-build.sh. Needs $TMPDIR/t.mp4, g15.mp4 (tools/mkclip.sh) and real.mp4.
# Each block is one line of ===== header, then the script's own output. M1 uses N=7, M8 is N=1 (inside m_size_mem).
# M1b reads first_frame_ms; M10..M12 repeat first frame, strip, scrub and export on real.mp4 (1280x720, 12 s).
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/m_common.sh"
BIN="${BIN:-$TMPDIR/bve}"; P="nice -n 19 taskset -c 0-2,6-8"; R="$TMPDIR/real.mp4"

measure_selftest() {
  local o
  o=$(bash "$D/measure.sh" 0 2>&1); [ $? = 2 ] && echo "PASS count 0 refused: $o" || echo "FAIL count 0"
  o=$(bash "$D/measure.sh" 4 2>&1); [ $? = 2 ] && echo "PASS count 4 (< 5) refused: $o" || echo "FAIL count 4"
  o=$(BIN=/nonexistent bash "$D/measure.sh" 5 2>&1); [ $? = 2 ] && echo "PASS missing binary refused: $o" || echo "FAIL missing binary"
  o=$(grep -c '^  blk "M' "$D/measure.sh"); [ "$o" = 12 ] && echo "PASS twelve blocks: $o" || echo "FAIL blocks: $o"
}

blk() { # blk TITLE CMD...: header, then the command; a failing block is reported and the sequence goes on
  local t=$1; shift; echo; echo "===== $t"
  "$@" || echo "BLOCK FAILED: $t (exit $?)"
}

if [ "${BASH_SOURCE[0]}" = "$0" ]; then
  [ "$1" = selftest ] && { measure_selftest; exit $?; }
  N="${1:-5}"; need_n "$N" || exit 2
  [ "$N" -ge 5 ] || { echo "N must be >= 5" >&2; exit 2; }
  need_bin "$BIN" || exit 2
  [ -f "$TMPDIR/t.mp4" ] && [ -f "$TMPDIR/g15.mp4" ] && [ -f "$R" ] || { echo "missing clips: tools/mkclip.sh, real.mp4" >&2; exit 2; }
  export BIN; echo "measure: N=$N bin=$BIN $(date +%F' '%T)"
  echo "machine: nproc=$(nproc) pinned=0-2,6-8 nice=19 kernel=$(uname -r) $(/usr/bin/ffmpeg -version | head -1 | cut -d' ' -f1-3) $(clang-18 --version | head -1)"
  echo "binary: $(stat -c %s "$BIN") bytes, sha256 $(sha256sum "$BIN" | cut -c1-16)"
  blk "M1 first window (N=7)"            $P bash "$D/m1_window.sh" "$BIN" 7
  blk "M1b first_frame_ms, empty and t.mp4" bash -c "$P bash $D/m_first.sh $BIN '' $N; $P bash $D/m_first.sh $BIN $TMPDIR/t.mp4 $N"
  blk "M2 strip miss/hit"                $P bash "$D/m2_strip.sh" "$BIN" "$TMPDIR/t.mp4" "$N"
  blk "M3 scrub"                         $P bash "$D/m3_scrub.sh" "$BIN" "$TMPDIR/t.mp4" "$N"
  blk "M4 export copy/re-encode + M5 duration check" $P bash "$D/m4_export.sh" "$N"
  blk "M6 idle CPU, 5 s, no timer"       $P bash "$D/m_idle.sh" "$BIN" "$N" 5
  blk "M8 binary size, idle RSS"         $P bash "$D/m_size_mem.sh" "$BIN" "$N"
  blk "M8b wgpu shared library"          bash -c 'for f in "$TMPDIR"/wgpu/lib/*.so; do [ -f "$f" ] && echo "$(stat -c "%s bytes" "$f") $(basename "$f")"; done'
  blk "M9 session peak RSS"              $P bash "$D/m9_session.sh" "$N"
  blk "M10 real.mp4 first_frame_ms, strip miss/hit, frame-0 execs" bash -c "$P bash $D/m_first.sh $BIN $R $N; $P bash $D/m2_strip.sh $BIN $R $N; $P bash $D/m_frame0.sh $BIN $R"
  blk "M11 real.mp4 scrub"               $P bash "$D/m3_scrub.sh" "$BIN" "$R" "$N"
  blk "M12 real.mp4 export (copy 0-6 s, re-encode 3-9 s)" env M4_REAL=only $P bash "$D/m4_export.sh" "$N"
  echo; echo "left: [$(pgrep -x bve)] ffmpeg [$(pgrep -x ffmpeg)]"; echo "measure done $(date +%T)"
fi
