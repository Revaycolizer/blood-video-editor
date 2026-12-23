#!/bin/bash
# M2: thumbnail strip time, cache miss vs hit (UI-SAFE: windows only via tools/win_safe.sh, own PID, killed after).
# Usage: DISPLAY=:1 bash tools/m2_strip.sh BIN CLIP [RUNS=5]   (BIN built by tools/ui-build.sh; CLIP from tools/mkclip.sh)
# Timing runs: stderr of BVE_TIMING=1 holds `strip_ms=`; the cache under $BVE_CACHE_DIR only (miss = emptied first).
# Count runs: the same launch under `strace -f -e trace=execve`; counts successful ffmpeg execs whose argv has the tile filter
# (the thumbnail strip; the frame-0 still fetched at open is not a strip exec).
# Baseline: the exact ffmpeg strip command taken from the trace, run bare RUNS times (wall ms).
D="$(cd "$(dirname "$0")" && pwd)"
. "$D/win_safe.sh"; . "$D/m_common.sh"

count_ffmpeg() { grep -c 'execve("/usr/bin/ffmpeg".*tile=.*= 0$'; }   # only the thumbnail-strip exec (frame 0 is fetched at open)

CD() { echo "$BVE_CACHE_DIR/blood-video-editor"; }
wipe() { rm -rf "$(CD)"/* 2>/dev/null; }  # only under $BVE_CACHE_DIR

timed() { # -> prints strip_ms of one run (empty when it never came)
  local err="$TMPDIR/m2_err.txt" v="" i; : > "$err"
  win_start bash -c 'exec env BVE_OPEN="$1" BVE_TIMING=1 "$0" 2>"$2"' "$BIN" "$CLIP" "$err" || { win_close; return 1; }
  for i in $(seq 1 200); do
    v=$(sed -n 's/^strip_ms=//p' "$err" | head -1); [ -n "$v" ] && break; sleep 0.05
  done
  win_close; echo "$v"
}

counted() { # -> prints the number of ffmpeg execs in one run, trace kept in $TR
  local i kid; : > "$TR"
  DISPLAY="$WIN_DISPLAY" BVE_OPEN="$CLIP" BVE_TIMING=1 strace -f -s 512 -e trace=execve -o "$TR" \
    nice -n 19 taskset -c 0-2,6-8 "$BIN" >/dev/null 2>"$TMPDIR/m2_cerr.txt" &
  local sp=$!; WIN_PID=""
  for i in $(seq 1 200); do
    grep -q '^strip_ms=' "$TMPDIR/m2_cerr.txt" && break; sleep 0.05
  done
  sleep 0.5                                   # a late second exec would still show
  kid=$(pgrep -P "$sp" | head -1); WIN_PID="$kid"; win_close; wait "$sp" 2>/dev/null
  count_ffmpeg < "$TR"
}

m2_selftest() {
  local o
  o=$(printf '1 execve("/usr/bin/ffmpeg", ["x", "-vf", "fps=1,tile=10x1"], 0x1) = 0\n1 execve("/usr/bin/ffmpeg", ["x", "-vf", "scale=640:360"], 0x1) = 0\n1 execve("/usr/bin/ffprobe", ["x"], 0x1) = 0\n2 execve("/usr/bin/ffmpeg", ["tile=1"], 0x1) = -1 ENOENT\n' | count_ffmpeg)
  [ "$o" = 1 ] && echo "PASS count_ffmpeg counts only the tile strip exec: $o" || { echo "FAIL count_ffmpeg: '$o'"; return 1; }
}
if [ "${BASH_SOURCE[0]}" = "$0" ] && [ "$1" = selftest ]; then m2_selftest; exit $?; fi

BIN="$1"; CLIP="$2"; N="${3:-5}"
need_bin "$BIN" && need_n "$N" && [ -f "$CLIP" ] || { echo "usage: m2_strip.sh BIN CLIP [RUNS]" >&2; exit 2; }
TR="$TMPDIR/m2_trace.txt"
case "$BVE_CACHE_DIR" in "$TMPDIR"/*) ;; *) echo "BVE_CACHE_DIR must be under TMPDIR" >&2; exit 2;; esac
export BVE_CACHE_DIR

miss=""; hit=""
for i in $(seq 1 "$N"); do
  wipe; v=$(timed); echo "miss run $i: strip_ms=${v:-NONE}"; miss="$miss$v"$'\n'
done
printf '%s' "$miss" | stats "M2 miss strip_ms" ms
wipe; timed >/dev/null                         # prime the cache with one run
for i in $(seq 1 "$N"); do
  v=$(timed); echo "hit run $i: strip_ms=${v:-NONE}"; hit="$hit$v"$'\n'
done
printf '%s' "$hit" | stats "M2 hit strip_ms" ms

wipe; echo "ffmpeg execs, miss: $(counted)"
sed -n 's/.*execve("\/usr\/bin\/ffmpeg", \(\[.*tile=.*\]\), 0x.*/\1/p' "$TR" | head -1 > "$TMPDIR/m2_argv.txt"
echo "ffmpeg execs, hit (cache primed by the run above): $(counted)"

vf=$(sed -n 's/.*"-vf", "\([^"]*\)".*/\1/p' "$TMPDIR/m2_argv.txt")
[ -n "$vf" ] || { echo "no ffmpeg argv in trace" >&2; exit 1; }
echo "baseline vf: $vf"
base=""
for i in $(seq 1 "$N"); do
  t0=$(date +%s%N)
  nice -n 19 taskset -c 0-2,6-8 /usr/bin/ffmpeg -nostdin -v error -y -i "$CLIP" -vf "$vf" -frames:v 1 \
    -f rawvideo -pix_fmt rgba "$TMPDIR/m2_base.raw"
  ms=$(( ($(date +%s%N) - t0) / 1000000 )); echo "bare ffmpeg run $i: ${ms} ms"; base="$base$ms"$'\n'
done
printf '%s' "$base" | stats "M2 bare ffmpeg" ms
rm -f "$TMPDIR/m2_base.raw"; wipe
exit 0
