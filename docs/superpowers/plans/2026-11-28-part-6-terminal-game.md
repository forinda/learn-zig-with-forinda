# Part 6: A Terminal Game Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (Felix: in-session, no subagents). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Part 6 of the course: the race becomes playable in the terminal. First the 2 200-line `main.zig` is split into
files (Felix), then pointers get a page of their own (Felix), then escape codes draw frames, raw mode reads keys as
they're pressed, a fixed-timestep loop runs the race in real time, and the player rides it: keys for effort, a live
HUD.

**Architecture:** As Parts 4 and 5: guide pages `src/pages/guide/terminal-game/33-..38-*.md` concept-first, `## In the
game` last; from step 33 on, "In the game" shows the game's files as a `::: code-group` (one tab per file) instead of
one long `main.zig`; lessons `src/pages/learn/terminal-game/33-..38-*.md` (Stretch in 38); code steps
`code/steps/33-..38-`; one illustration.

**Tech Stack:** Zig 0.17.0; the course site (clarusjs 0.19, theme-docs 0.6, content 0.8: code groups).

**Spec:** docs/superpowers/specs/2026-11-28-course-design.md (Curriculum Part 6; "split the game into files at the
start of Part 6").

Plan 6 of 13.

## Global Constraints

- Zig 0.17.0; every step builds, tests and runs (`pnpm steps`) on Linux, macOS and Windows in CI.
- **CI has no terminal**: `check-steps` gives the game empty stdin that isn't a TTY. From step 35 on, the game checks
  `isTty` and, with no terminal, runs the old line-by-line output (one race, defaults). Everything interactive is
  behind that check.
- Raw mode is restored on every way out: `defer` on the normal path and errors; the page says plainly that a panic
  skips defers, and how to fix a terminal left raw (`reset` / `stty sane`).
- Windows: ANSI via `std.Io.File.enableAnsiEscapeCodes`; raw keys need `extern "kernel32"` declarations
  (`GetConsoleMode`, `SetConsoleMode`, `WaitForSingleObject`), since 0.17's std has no console bindings. They compile
  in CI; the PR says they weren't run on Windows by us.
- Every snippet, escape sequence, byte sequence and timing quoted from a real run (raw-mode runs under `script` for a
  pseudo-terminal); Zig blocks ≤ 15 lines; generic programming names; no AI attribution.

## Verified 0.17 facts (planning probe)

- `std.Io.File.stdin().isTty(io)`, `.enableAnsiEscapeCodes(io)`, `.supportsAnsiEscapeCodes(io)`.
- `std.posix.tcgetattr(fd)` / `tcsetattr(fd, .NOW, t)`; `t.lflag.ICANON`, `t.lflag.ECHO`; `t.cc[@intFromEnum(std.posix.V.MIN)]`
  (0 with `V.TIME` 0: `std.posix.read` returns at once, 0 bytes when no key).
- Keys as bytes: `w` → 119; up arrow → 27, 91, 65 (`ESC [ A`).
- `io.sleep(.fromMilliseconds(10), .awake)`; `std.Io.Timestamp.now(io, .awake)`, `untilNow`.
- No `GetConsoleMode`/`SetConsoleMode` in `std.os.windows` (removed); `windows.ENABLE_VIRTUAL_TERMINAL_PROCESSING` exists.

## Review Focus

1. No TTY (CI, pipes): every step still prints a whole race and exits 0; nothing waits for a key.
2. The terminal is always restored: quitting with `q`, an error mid-race, and the end of the race all leave cooked mode
   and a visible cursor (a test with a fake terminal records the restore).
3. Key decoding: arrows split across two reads, an unknown escape sequence, and several keys in one read all decode
   correctly (tests feed bytes).
4. Fixed timestep: the race result is identical however fast frames are drawn (test: same inputs, 1, 7 and 60 frames
   per second of game time).
5. The split into files keeps every test running: `zig build test` counts the same tests before and after step 33.

---

### Task 1: Code steps 33–38

- **33-files** — split `main.zig` into `main.zig` (main, playRace, the questions), `race.zig` (Rider, Race, Event,
  marks, order, splits), `course.zig` (Segment, Course, Terrain, parsing, profile, search), `field.zig` (roster,
  loadField), `text.zig` (feed, Horspool, wrap, editDistance, trie), `map.zig` (graph, routes, season), `input.zig`
  (askLine and friends), `screen.zig` later. `pub` on what other files use; tests move with their code; `main.zig`'s
  `test { _ = @import("race.zig"); ... }` keeps them all running. Output identical to step 32; test count identical.
- **34-pointers** — a frame buffer for the next steps: `Screen { cells: []u8, width: usize, height: usize }` with
  `row(y) []u8`, `at(x, y) *u8`, `clear()`, and `drawRoad` writing into a row. Pointer types in use: `*Race` across
  files, `*u8` into the grid, `[]u8` rows, `*[n]u8` from arrays. Tests: `at` and `row` agree; a write through `at`
  shows in `row`.
- **35-escape-codes** — watch mode: with a TTY, each kilometre is a redrawn frame (`ESC[H`, `ESC[2J`, hide/show
  cursor, colours for you and the leader) built in the Screen and written in one go; without a TTY, the old output.
  `enableAnsiEscapeCodes` on Windows. Tests: the frame's bytes for a small race (fixed writer).
- **36-raw-keys** — `Terminal` with `enterRaw`/`restore` (POSIX termios; Windows kernel32 externs behind
  `builtin.os.tag`), `pollKey() ?Key` (non-blocking), `Key = union(enum) { char: u8, up, down, left, right, escape }`
  decoded from bytes (`KeyDecoder` keeps a partial sequence between reads). In the race: `q` quits, space pauses.
  Tests: decoder on split sequences, unknown sequences, several keys in one read.
- **37-game-loop** — real time: a fixed-timestep loop (an accumulator of real time, one race step per fixed slice,
  frames drawn as fast as the terminal allows, `io.sleep` between), a speed setting (`+`/`-`: 1×, 5×, 20× game time).
  Tests: identical results at different frame rates; the accumulator never runs more than N steps per frame.
- **38-playable** — your rider: up/down set your effort (5 levels, speed ×0.9 to ×1.1, the top levels cost energy that
  drains and recovers, shown as a bar), the HUD shows time, km to go, place, gap to the leader and the next mark.
  Tests: effort changes speed; energy runs out at the top level and forces the effort down; the HUD line.

- [ ] Steps 33–38, each RED then GREEN (33: same output, same test count), output captured (TTY runs under `script`).
- [ ] `check-steps` ok 01–38 (no TTY); `diff-steps`; commit per step.

### Task 2: Guide pages 33–38

Files `src/pages/guide/terminal-game/33-one-file-per-job.md`, `34-pointers.md`, `35-escape-codes.md`,
`36-reading-keys.md`, `37-the-game-loop.md`, `38-riding-the-race.md`. Group "A terminal game", order 1..6.

- **33 One file per job:** `@import` of your own files, `pub`, what goes where (by job, not by type), tests in each
  file and how `main.zig` pulls them in, import cycles; which split when.
- **34 Pointers:** every pointer type side by side (`*T`, `*const T`, `[*]T`, `[]T`, `*[N]T`, sentinels `[:0]u8`,
  `?*T`), `&` and `.*` as one idea, const pointer vs const pointee, no arithmetic on `*T` (and `[*]T` when you must),
  slices as pointer + length, `@fieldParentPtr` revisited, alignment in one paragraph; which pointer when.
- **35 Escape codes:** what a terminal does with `ESC [`, the common codes (cursor, clear, colours, hide cursor),
  building a frame and writing it once (no flicker), TTY or not, Windows; which output when.
- **36 Reading keys:** cooked vs raw mode, termios, non-blocking reads, keys as byte sequences, decoding across reads,
  restoring the terminal (and what a panic does), Windows; which input when.
- **37 The game loop:** variable vs fixed timestep, the accumulator, sleeping, speed-up, determinism; which loop when.
- **38 Riding the race:** putting it together: effort and energy, the HUD, the race you can lose.

### Task 3: Lessons 33–38

Competencies (course.ts gains the first): 33, 34 "I can split a program into files and pass pointers between them";
35 "I can draw a frame of text and redraw it smoothly"; 36 "I can read keys from the terminal as they are pressed";
37, 38 "I can run a game loop at a fixed timestep". Exercises: 33 move the courses into `courses.zig`; 34
`Screen.fill(rect, byte)`; 35 a colour for each rider's letter; 36 `p` for pause with a "paused" banner; 37 a frame
counter in the corner; 38 a sprint key that costs energy. Stretch (38, Part 6's create task): a time trial: you
alone against the clock on your choice of course, a best time kept for the session, and tests for the timing.

### Task 4: Art

public/art/agama-game.svg: Agama at a keyboard, arrow keys highlighted, a race frame on screen.

### Task 5: Check and PR

All checks; screenshots; self-review against the Review Focus; PR with rulings, and a line that the Windows raw-mode
path compiles in CI but wasn't run interactively.
