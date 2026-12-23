# Measurements (final binary)

Run: `DISPLAY=:1 nice -n 19 taskset -c 0-2,6-8 bash tools/measure.sh 5 > $TMPDIR/measure.log` (2026-12-23, 15:00 EAT).
Binary: release `bve`, 2160272 bytes, built by `tools/ui-build.sh` after the critique fixes (frame 0 at open,
focus ring, header band). TEST `passed=136`. One window or process at a time; every window opened through
`tools/win_safe.sh` and closed after its run. Budgets are D3 (01-spec.md): budgets, not guarantees.

## The nine numbers

| # | What | N | min / median / max | Baseline | Budget and verdict |
|---|---|---|---|---|---|
| M1 | launch to first own window | 7 | 129 / 134 / 144 ms | 137 ms median (C1 build) | none set; reported. Run 1 was not truly cold |
| M2 | strip, cache miss (`strip_ms`) | 5 | 197 / 199 / 220 ms | bare strip ffmpeg 48 / 50 / 52 ms | <= 250 ms: PASS (floor effect, see below) |
| M2 | strip, cache hit (`strip_ms`) | 5 | 204 / 218 / 222 ms | 0 ffmpeg execs | <= 250 ms PASS; hit = 0 strip execs: PASS (miss 1) |
| M3 | scrub, drag input to pixels | 35 frames (5 drags) | 60 / 87 / 110 ms | bare frame 56 / 63 / 76 ms | <= 150 ms: PASS |
| M4 | export copy (g15, 1.0 to 2.0 s) | 5 | 108 / 110 / 111 ms | bare ffprobe 41 + bare copy 42 = 83 ms | <= 300 ms: PASS |
| M4 | export re-encode (t, 0.5 to 2.5 s) | 5 | 108 / 110 / 111 ms | spec grounding 91 ms (single run) | none set; reported |
| M5 | output duration (`ffprobe`) | 5 + 5 | re-encode 2000 ms every run; copy 1133 ms every run | spans 2000 and 1000 ms | re-encode = span +-0.1 s: PASS. Copy +133 ms: see below |
| M6 | idle CPU, effect off | 5 | 0 / 0 / 0 ticks per 5 s | spike 0 ticks | ~0: PASS |
| M6 | CPU, effect on (30 fps) | 5 | 3.40 / 3.80 / 4.00 % of one core | none | <= 10 %: PASS |
| M7a | Tick-to-Tick gap, effect on | 5 x 300 | session medians 34 / 34 / 34 ms (all gaps 33-35) | FRAME_MS = 33 | median <= 40 ms: PASS |
| M7b | `.Draw` arm time, effect on | 5 x 300 | 0 / 0 / 0 ms (every frame) | none | median <= 16 ms: PASS (see below) |
| M8 | release binary size | 1 | 2160272 bytes | spike ui5 1533584 bytes | <= +25 % (1.92 MB): FAIL, +40.9 % |
| M8 | wgpu-native `.so`, separate | 1 | 9330952 bytes | not in the binary | not part of the budget |
| M9 | peak RSS, whole session (VmHWM) | 5 | 161644 / 161684 / 161756 kB | spike 148 MB; idle now 153708 / 153944 / 154120 kB | <= +25 % (185 MB): PASS (+9.2 %; idle +4.0 %) |

The size verdict is a FAIL and stays one: the UI, trim, export and fluid code add 0.63 MB over the spike's
single window. It was already over budget at C1 (2.03 MB, +32 %).

## Notes on single numbers

- M2: miss and hit read the same (~200 ms) because `strip_ms` stops at the first Tick, and the first Tick
  cannot run before the window is up (cause below). Bare strip ffmpeg is 50 ms, so the real miss cost is hidden
  under window start-up. The honest strip evidence is the exec count: 1 strip ffmpeg on a miss, 0 on a hit
  (`tools/m2_strip.sh` counts only argv with the `tile=` filter; the frame-0 still ffmpeg is not a strip exec).
- M5 copy: 1133 ms for a 1000 ms span. Not a group-of-pictures effect (r1a): ffmpeg ends a stream copy by packet
  decode time (dts), which lags display time by the 2-frame B-reorder delay of this stream (`has_b_frames=2`; 2 frames
  at 15 fps = 133 ms). `-t 0.8666` gives 1.000000 s, `-t 0.8667` gives 1.066667 s.
  Re-encode is exact. The spec's +-0.1 s rule covers the re-encode output only; the UI says so (ad04817).
- M7b: the numbers above were taken with whole-millisecond `Clock` reads (0 means under 1 ms); the app now reports
  `frame_us` (microseconds, the whole Draw arm including `after_draw`), so re-measure before quoting a new figure. Cross-check from M6 on: 3.8 % of one core at 30 frames per second is
  about 1.3 ms of CPU per frame for everything (tick, update, draw, submit), well under 16 ms.

## Why a strip cache HIT took ~219 ms (cause found, no app change)

1. Same launch, no strace, 5 runs, hit: `strip_ms` / `first_frame_ms` = 197/197, 222/222, 225/224, 196/195,
   235/234. The hit's `strip_ms` equals the time to the first drawn frame.
2. `strace -f -tt` of a hit: the cache file `...-10x114x64.rgba` is opened right after the probe (strip load is
   synchronous in `strip_start`, `strip_t0` set there), then libvulkan, nvidia, wgpu and the X11 connect follow.
   `write(2, "strip_ms=..")` comes after the window and GPU set-up. The Tick that polls the finished job is queued
   by `App.kick` when the loop starts, and the loop starts the window first. Strace inflates the set-up to
   3.4 s; without it the set-up is ~200 ms.
3. So it is not POLL_MS (16 ms), not the probe (41 ms, before `strip_t0`), and not ffmpeg. It is window and GPU
   start-up counted inside `strip_ms`.

Cheap fix (not done, app code is out of this card): take `strip_t0` at the first Tick or first frame, or
emit `strip_ms` for a hit at `strip_begin`. The hit is in memory by then; the number would drop to about 1 ms.

## Why export takes ~110 ms against ~62 to 91 ms of bare ffmpeg

`strace -f -tt` of one copy export (click to `export_ms=112`; strace slows each step a little):

    +0 ms    ffprobe (keyframes around in and out) exec
    +42 ms   ffprobe exits, ffmpeg -c copy exec
    +87 ms   ffmpeg exits
    +112 ms  link of the `.part` into place, `export_ms` written

- 41 ms is the keyframe ffprobe (bare 41 ms), run before the ffmpeg so the plan can pick copy or re-encode.
- 42 ms is the ffmpeg itself (bare 42 ms). Together 83 ms, inside the 62 to 91 ms range of the single bare runs.
- ~25 ms is detection: the exit is seen at the next Tick (FRAME_MS 33 ms, `Proc.poll` waits at most POLL_MS 16).
Cheap fix (not done): while exporting, poll at a shorter interval (about 10 ms); it removes most of the 25 ms. The
two sequential processes are the design (one probe, one ffmpeg) and stay.

## Commands and machine limits

    tools/measure.sh 5            all nine, one at a time      tools/m2_strip.sh selftest, tools/measure.sh selftest
    tools/m1_window.sh m2_strip.sh m3_scrub.sh m4_export.sh m_idle.sh m7_frame.sh m_size_mem.sh m9_session.sh

Machine: `nproc` = 6 as run (affinity cpus 0-2,6-8 of 12 threads, 6 cores), `nice -n 19` for everything, kernel
7.0.0-44-generic, ffmpeg 6.1.1, clang 18.1.3, X11 on the owner's desktop (DISPLAY=:1) with an NVIDIA Vulkan
driver; not a quiet or dedicated box, so the spread is real. Whole-ms clocks. Tiny 3 s 320x180 clips only: strip,
scrub and export times will grow with larger files. Linux X11 only.
