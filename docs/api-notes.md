# API notes (Blood 0.0.19; every fact has the command that proved it)

Run from the repo root as `P="nice -n 19 taskset -c 0-2,6-8"; B=~/.blood/bin/blood`. TEST = the release wrapper form
of the plan shorthand. Probes lived in a scratch package (`scratch/tmp/apiprobe`, not tracked).

## Layout
- Subfolders under one namespace: `edit/errors.blood` and `edit/errors_tests.blood` both say
  `namespace blood_video_editor`; `$P $B check` -> `ok: check`; TEST picks their tests up (`passed=3`).
- Dev `blood test` (no ui deps) links here; with the `ui` deps only the wrapper form links:
  `BLOOD_CC=$PWD/tools/blood-cc.py SPIKE_TMP=$TMPDIR $P $B test --release`. After editing `package.blood` run `$P $B pkg lock`
  (10 verified dependencies); `bash tools/fetch-wgpu.sh` once.
- A test body needs no `fails` row: `?` inside `test "..." { }` fails the test (compiler hint, `blood test`).
- Enum variants are written leading-dot in a literal: `[.ZenityMissing, .ExportFailed("x")]`.

## Fs (`$B map --sig std.sys.Fs` lists only part; `stat`, `rename`, `remove`, `exists` resolve by use)
- Probe test under `provide { std.sys.MemFs }` PASSED: `std.sys.write_text(p, s)?`, `std.sys.Fs.stat(p)?` (field `len`,
  also `kind`, `modified`; `size` does not exist), `std.sys.Fs.rename(a, b)?`, `std.sys.Fs.exists(p)? -> bool`,
  `std.sys.Fs.remove(p)?`.
- `std.sys.Fs.link_os(OsPath.from_str(a), OsPath.from_str(b))?` PASSED on MemFs (hard link; `exists(b)`).
- `std.sys.Fs.write_atomic(path, bytes)` (temp sibling + rename) exists; `copy_file`, `create_dir`, `lstat` too.
- `provide { std.sys.MemFs }` gives a whole in-memory Fs (`write_text`, `read_text`, `list`, `rename`, `remove`, `stat`).
  It is the only thing that lets cache, `.part` and rename logic run without a disk.

## Process
- `std.sys.Process.run(cmd) -> Output { stdout, status, .. }` fails `IoError, Nonzero`; `std.sys.argv_command(Vec<str>)`
  builds the command from an argument list (no shell).
- `provide { std.sys.Process.Test }`: PASSED probe: `run` of `/usr/bin/false` returns stdout `""` and no `Nonzero`
  (doc: empty program -> NotFound, every other command exit 0, empty output). It does NOT script children.
- `std.sys.spawn_io(cmd, SpawnOptions.piped()) -> IoChild` under `Process.Test`: FAILED with `std.sys.IoError`.
  So a fake child needs our own seam (`service Proc`, see `docs/api-notes-proc.md`).
- `IoChild` (all `pub`, from `$B map --sig std.sys.IoChild`): `read_stdout_within(mut c, mut into: Bytes, timeout_ns: u64) -> u64`
  and `read_stderr_within` (same shape, nanoseconds), `try_wait(mut c) -> Option<Exit>`, `wait(move c) -> Exit`,
  `wait_within(mut c, ns) -> Option<Exit>`, `abort(move c)`, `close(move c) -> Output`, `close_exit(move c) -> Exit`, `pid(c)`.
  The child is linear: consume it with `wait`/`abort`/`close` on every path (spike.md item 4).
- `SpawnOptions { stdin: StdinMode.Null, stdout: Stream.Capture, stderr: Stream.Null, own_group, reset_sigpipe }` literal
  compiled in `spike/proc/stream.blood`; `std.sys.arg(mut cmd, s)` appends.

## Time
- `provide { std.sys.Clock.Test }` PASSED: `std.sys.Clock.Test.reading() -> u64`, `.advance(std.time.millis(40))`,
  `.set_step(d)`, `.reset()` (service `std.sys.Clock.TestControl`). `Clock.Fixed` is the stateless one.

## verify
- `verify.property(seed: 7, trials: 50) { mut t => let x = t.draw<u64>() ; <bool> }` PASSED (dep
  `Dep { name: "verify", source: .Blood }`, `pkg lock`). Also `t.pick(n)`, `t.uint_span(lo, hi)`, `t.vec(max, elem)`
  (`$B guide testing`).

## Services and layers (A11)
- A `service` in one file and its `layer`s in two others, with `needs` chains, compile and run:
  `layer Proc.Live: Proc needs { std.sys.Process }` and `provide { Proc.Live, std.sys.Host }` in a test. See `docs/api-notes-proc.md`.

## Not available / not found
- `Process.Test` scripting of `spawn_io` children: not available (IoError above).
- `blood guide std` has no `Fs.stat/rename/remove` line; only use proves them.
