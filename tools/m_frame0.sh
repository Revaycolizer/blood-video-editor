#!/bin/bash
# Frame-0 cache proof (UI-SAFE: window only via tools/win_safe.sh, own PID). Opens CLIP twice under `strace -f -e trace=execve`:
# run 1 cold cache (expects 1 strip ffmpeg + 1 frame-0 ffmpeg), run 2 warm cache (expects 0 ffmpeg: no strip, no frame 0).
# The probe is ffprobe, counted apart. A frame-0 child is the ffmpeg exec with the `-frames:v 1` argv and no `tile=`.
# Usage: DISPLAY=:1 bash tools/m_frame0.sh BIN CLIP        selftest: bash tools/m_frame0.sh selftest
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/win_safe.sh"; . "$D/m_common.sh"
ok() { grep -c "execve(\"/usr/bin/$1\"$2.*= 0\$"; }       # ok NAME GREP-FILTER: successful execs
f_strip() { grep 'execve("/usr/bin/ffmpeg"' | grep -c 'tile=.*= 0$'; }
f_all() { ok ffmpeg ""; }
f_zero() { grep 'execve("/usr/bin/ffmpeg"' | grep -v 'tile=' | grep -c '= 0$'; }
f_probe() { ok ffprobe ""; }
run_open() { # TRACE: one open of CLIP under strace, until strip_ms and the 1 s after it
  local tr="$1" sp kid i; : > "$tr"
  DISPLAY="$WIN_DISPLAY" BVE_OPEN="$CLIP" BVE_TIMING=1 strace -f -s 512 -e trace=execve -o "$tr" \
    nice -n 19 taskset -c 0-2,6-8 "$BIN" >/dev/null 2>"$TMPDIR/f0_err.txt" & sp=$!; WIN_PID=""
  for i in $(seq 1 300); do grep -q '^strip_ms=' "$TMPDIR/f0_err.txt" && break; sleep 0.05; done
  sleep 1; kid=$(pgrep -P "$sp" | head -1); WIN_PID="$kid"; win_close; wait "$sp" 2>/dev/null
}
report() { echo "$1: strip ffmpeg=$(f_strip < "$2") frame-0 ffmpeg=$(f_zero < "$2") all ffmpeg=$(f_all < "$2") ffprobe=$(f_probe < "$2")"; }
if [ "$1" = selftest ]; then
  t=$(printf '1 execve("/usr/bin/ffmpeg", ["f","-vf","fps=1,tile=10x1"], 0x1) = 0\n1 execve("/usr/bin/ffmpeg", ["f","-ss","0","-frames:v","1"], 0x1) = 0\n1 execve("/usr/bin/ffprobe", ["p"], 0x1) = 0\n')
  [ "$(echo "$t" | f_strip)$(echo "$t" | f_zero)$(echo "$t" | f_all)$(echo "$t" | f_probe)" = 1121 ] && echo "PASS counters" || echo "FAIL counters"; exit 0
fi
BIN="$1"; CLIP="$2"; need_bin "$BIN" && [ -f "$CLIP" ] || { echo "usage: m_frame0.sh BIN CLIP" >&2; exit 2; }
case "$BVE_CACHE_DIR" in "$TMPDIR"/*) ;; *) echo "BVE_CACHE_DIR must be under TMPDIR" >&2; exit 2;; esac
rm -rf "$BVE_CACHE_DIR/blood-video-editor"; mkdir -p "$BVE_CACHE_DIR"
run_open "$TMPDIR/f0_cold.txt"; report "open 1 (cold)" "$TMPDIR/f0_cold.txt"
echo "cache after open 1: $(ls "$BVE_CACHE_DIR/blood-video-editor" | sed 's/^.*\.//' | sort | uniq -c | tr '\n' ' ')"
run_open "$TMPDIR/f0_warm.txt"; report "open 2 (warm)" "$TMPDIR/f0_warm.txt"
rm -rf "$BVE_CACHE_DIR/blood-video-editor"
echo "left: bve [$(pgrep -x bve | tr '\n' ' ')] ffmpeg [$(pgrep -x ffmpeg | tr '\n' ' ')]"
