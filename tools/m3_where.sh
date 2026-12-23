#!/bin/bash
# Where does a scrub frame's time go? One drag under `strace -f -tt` (execve, exit_group, write; only the fd-2 prints are read), per frame:
#   exec->exit  = the ffmpeg child's own wall time (spawn, seek, decode, scale, write the file)
#   exit->print = what the app adds after the child is gone: Tick wait + poll, read of the file, upload, draw
# strace slows every traced call a little, so read the split, not the absolute sum.
# Usage: DISPLAY=:1 bash tools/m3_where.sh BIN CLIP     UI-SAFE: window via tools/win_safe.sh ids, own PID only.
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/win_safe.sh"; . "$D/m_common.sh"
BIN="$1"; CLIP="$2"; TR="$TMPDIR/m3w_trace.txt"; ERR="$TMPDIR/m3w_err.txt"
need_bin "$BIN" && [ -f "$CLIP" ] || { echo "usage: m3_where.sh BIN CLIP" >&2; exit 2; }
: > "$TR"; : > "$ERR"
DISPLAY="$WIN_DISPLAY" BVE_OPEN="$CLIP" BVE_TIMING=1 strace -f -tt -s 64 -e trace=execve,exit_group,write --seccomp-bpf -o "$TR" \
  nice -n 19 taskset -c 0-2,6-8 "$BIN" >/dev/null 2>"$ERR" & sp=$!
for i in $(seq 1 300); do grep -q '^strip_ms=' "$ERR" && break; sleep 0.05; done; sleep 1
WIN_PID=$(pgrep -P "$sp" | head -1); WIN_ID=""
for id in $(DISPLAY="$WIN_DISPLAY" xdotool search --pid "$WIN_PID" 2>/dev/null); do
  w=$(DISPLAY="$WIN_DISPLAY" xwininfo -id "$id" 2>/dev/null | awk '/Width:/{print $2}'); [ "${w:-0}" -gt 50 ] && { WIN_ID=$id; break; }
done
[ -n "$WIN_ID" ] || { echo "no window for pid $WIN_PID"; win_close; exit 1; }
win_geom; Y=564
win_move 71 "$Y"; sleep 0.3; win_move 68 "$Y"; sleep 0.3; win_drag 68 "$Y" 268 "$Y" 20; sleep 1.2
win_close; wait "$sp" 2>/dev/null
awk '
function ms(t,  a){ split(t, a, ":"); return (a[1]*3600 + a[2]*60 + a[3]) * 1000 }
/execve\("\/usr\/bin\/ffmpeg".*-frames:v/ { st[$1] = ms($2) }
/exit_group/ && ($1 in st) && !($1 in en) { en[$1] = ms($2); order[++n] = $1 }
/write\(2, "scrub_ms=/ { pr[++p] = ms($2); v[p] = $0; sub(/.*scrub_ms=/, "", v[p]); sub(/\\n.*/, "", v[p]) }
END { for (i = 1; i <= n && i <= p; i++) { k = order[i]
        printf "frame %d: ffmpeg %.0f ms, exit->print %.0f ms, scrub_ms %s\n", i, en[k]-st[k], pr[i]-en[k], v[i] } }' "$TR"
