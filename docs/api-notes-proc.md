# Proc seam: the working shape (T1.2a proof)

Proof package: `scratch/tmp/procproof` (not tracked): `proc.blood` (service), `proc_live.blood` (`layer Proc.Live`),
`proc_fake.blood` (`layer Proc.Fake`), `state.blood` (Table, State), `proof_tests.blood`. Result: primary shape compiles
and runs, 2 tests pass. NO fallback (F0/F1) was needed. A6 max `poll` call = 4.07 ms (4.07, 4.09, 4.50 ms in 5 runs;
bounded by the 4 ms `read_stdout_within`, limit was 10 ms).

## Types (all plain except the linear child)
- `@derive(Copy) pub struct Handle { pub id: u64 }` = index into the table; never reused.
- `pub struct Chunk { pub text: str, pub done: bool }`.
- `pub struct Table { kids: Vec<Option<std.sys.IoChild>>, left: Vec<u64>, code: Vec<Option<i32>> }`; `kids` is built with
  `Vec.new_linear<Option<std.sys.IoChild>>()`. `left` and `code` are plain numbers: Fake scripts with them, Live stores the exit code.
- `pub struct State { table: Table, polls: u64 }`. A linear field makes `Table` and `State` linear: not Clone, must be consumed:
  `State.close(move st)` destructures and `Vec.drain_with(move kids) { move slot => match move slot { .Some(c) => abort(move c) .None => {} } }`.

## Service (one table argument on EVERY method; the interface in the plan had `spawn(argv)` only)
    pub service Proc {
        fn spawn(mut t: Table, argv: Vec<str>) -> Handle
        fn poll(mut t: Table, h: Handle, ms: u64) -> Chunk
        fn try_wait(mut t: Table, h: Handle) -> Option<i32>
        fn abort(mut t: Table, h: Handle)
    }
- `pub layer Proc.Live: Proc needs { std.sys.Process }` in its own file; `pub layer Proc.Fake: Proc` in another. Tests wire
  `provide { Proc.Fake, std.sys.Process.Test }` (State.close needs Process) and `provide { Proc.Live, std.sys.Host }`.
- Callers: `fn begin(mut st: State, argv) -> Handle needs { Proc } { Proc.spawn(mut st.table, argv) }`; poll in another fn.

## Linear-child rules the compiler enforced (each was a real error)
- `t.kids[i] = .Some(move c)` is refused (`linear_not_consumed` on `t`): use `std.mem.replace(mut t.kids[i], .Some(move c))` and
  consume the returned old value (`Table.put`). Take out with `std.mem.replace(mut t.kids[i], .None)`, then `match move slot`.
- Live `poll`: take child out, `read_stdout_within(mut c, mut buf, ms * 1000000)` (nanoseconds), `try_wait(mut c)`; finished ->
  store the code, `IoChild.abort(move c)` (reaps); else put back. Every path consumes `c`.
- Live `abort`: take out, `IoChild.abort(move c)`, store code -1. Exit mapping: `Exit.Code(n)` has `n: u8` -> `n.to_i32()`.
- Spawn failure: push `.None` and code 127 so the handle stays valid; `poll` answers `done: true`.
- A test must not leave a linear value on an early `?`: use `_ => 2` arms (no `?`) before `State.close`.
- `try { run(..)? ; 0 } catch { std.sys.Nonzero { .. } => 1, _ => 2 }` to read a non-zero exit (a bare `try` with two
  failures is a type error).

## Verified by the live test
- `/bin/sleep 1.37` and `ffmpeg -progress pipe:1 -t 1` held across calls; 23-25 polls cycling `ms` 0..4; progress lines seen.
- `abort` from the stored slot: `try_wait` -> `.Some(_)`, `pgrep -f "[s]leep 1.37"` exits 1 (no process). Removing the `kill` call
  turns the test red (mutation run). Pitfall: a pgrep pattern that also appears in the harness shell line matches that shell.
- Not verified: a linear `State` inside the real `ui.app` loop (T1.3 does that); if the loop demands Clone, use F0/F1.
