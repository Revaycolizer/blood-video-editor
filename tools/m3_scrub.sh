#!/bin/bash
# M3: scrub latency (drag input to pixels), from the `scrub_ms=` lines the app emits under BVE_TIMING=1.
# Usage: DISPLAY=:1 bash tools/m3_scrub.sh BIN CLIP [DRAGS=5]     Self-test: bash tools/m3_scrub.sh selftest
# Each drag is one launch of tools/drive.sh (20 inputs of +10 px). Per drag: frames fired = scrub_ms lines,
# dropped = inputs - fired (a newer drag position replaced the frame in flight). Budget: <= 150 ms.
# Baseline: the exact frame command (cmd_frame), run bare 5x.
D="$(cd "$(dirname "$0")" && pwd)"; . "$D/m_common.sh"

vals() { sed -n 's/^scrub_ms=\([0-9][0-9]*\)$/\1/p' "$1"; }

m3_selftest() {
  local f="$TMPDIR/m3_self.txt" o
  printf 'scrub_ms=70\nnoise\nscrub_ms=x\nscrub_ms=90\nscrub_ms=\n' > "$f"
  o=$(vals "$f" | tr '\n' ' '); [ "$o" = "70 90 " ] && echo "PASS parse: $o" || echo "FAIL parse: '$o'"
  o=$(vals "$f" | stats s ms); [ "$o" = "s n=2 min=70 median=80 max=90 ms" ] && echo "PASS stats: $o" || echo "FAIL stats: '$o'"
  : > "$f"; o=$(vals "$f" | wc -l); [ "$o" = 0 ] && echo "PASS empty" || echo "FAIL empty"
  rm -f "$f"
}
if [ "${BASH_SOURCE[0]}" = "$0" ] && [ "$1" = selftest ]; then m3_selftest; exit $?; fi

BIN="$1"; CLIP="$2"; N="${3:-5}"; IN=20
need_bin "$BIN" && need_n "$N" && [ -f "$CLIP" ] || { echo "usage: m3_scrub.sh BIN CLIP [DRAGS]" >&2; exit 2; }
ALL=""; ERR="$TMPDIR/m3_err.txt"
for i in $(seq 1 "$N"); do
  bash "$D/drive.sh" "$BIN" "$CLIP" "$ERR" 68 "$IN" 10 | head -1 | sed "s/^/drag $i: /"
  v=$(vals "$ERR"); f=$(printf '%s' "$v" | grep -c .)
  echo "drag $i: frames fired=$f dropped=$((IN - f)) scrub_ms: $(echo $v)"
  ALL="$ALL$v"$'\n'
done
printf '%s' "$ALL" | grep . | stats "M3 per-frame scrub_ms" ms
base=""
for i in $(seq 1 "$N"); do
  t0=$(date +%s%N)
  nice -n 19 taskset -c 0-2,6-8 /usr/bin/ffmpeg -nostdin -v error -y -ss 1.000 -i "$CLIP" -frames:v 1 \
    -vf scale=640:360 -f rawvideo -pix_fmt rgba "$TMPDIR/m3_base.raw"
  ms=$(( ($(date +%s%N) - t0) / 1000000 )); echo "bare frame run $i: ${ms} ms"; base="$base$ms"$'\n'
done
printf '%s' "$base" | stats "M3 bare frame" ms; rm -f "$TMPDIR/m3_base.raw"
max=$(printf '%s' "$ALL" | grep . | sort -g | tail -1)
[ -n "$max" ] && [ "$max" -le 150 ] && echo "budget <= 150 ms: PASS (max $max)" || { echo "budget <= 150 ms: FAIL (max '$max')"; exit 1; }
