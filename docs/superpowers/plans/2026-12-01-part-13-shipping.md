# Part 13: Shipping Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (Felix: in-session, no subagents). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The last part. The game is finished; this part makes it fast where that matters and puts it in other
people's hands. Measure before changing anything (build modes, a benchmark that can't be optimised away, a
profiler), speed up what the measurement points at (the hot spot, then every core), lay data out for the machine
where a measurement says it pays, and ship: versioned, stripped release builds for three systems made by CI from a
tag, with a README someone else can start from.

**Architecture:** As before: guide pages `src/pages/guide/shipping/64-..67-*.md`, lessons
`src/pages/learn/shipping/64-..67-*.md` (Stretch in 67), code steps `code/steps/64-..67-`. New code: `src/bench.zig`
(a benchmark program and `zig build bench`), a parallel `countWins` in `stats.zig`, a big-field mode for the DOD
step, the version in `build.zig.zon` passed in through build options, and `.github/workflows/release.yml` in the step
(a workflow a learner copies into their own repo; this repo's CI only builds it).

**Spec:** docs/superpowers/specs/2026-11-28-course-design.md ("13 Shipping: profiling, data-oriented design where it
pays, release builds for every system, handing it over"; Hero: "SIMD (`@Vector`) as optional").

## Global Constraints

- Zig 0.17.0; `check-steps` on three systems; every snippet, timing and size run for real and quoted verbatim.
- Timings vary by machine: pages give the machine (12 cores, Linux) and show ratios, and tests never assert a timing,
  only that results stay identical (determinism).
- Zig blocks ≤ 15 lines; no AI attribution; the game stays light (no new dependencies).

## Verified facts (planning probe, step 63, this machine, `stats 5000`)

| Mode | stats 5000 | tour size |
|---|---|---|
| Debug | 12.56 s | 41.0 MB |
| ReleaseSafe | 0.76 s | 11.1 MB |
| ReleaseFast | 0.50 s | 11.2 MB |
| ReleaseSmall | 1.55 s | 1.1 MB |

- `@sizeOf(Rider)` is 72 bytes (align 8): the step loop reads about 30 of them per rider.
- `perf` is installed but `kernel.perf_event_paranoid` is 4 here: recording needs it at 2 or lower
  (`sudo sysctl kernel.perf_event_paranoid=1`, Felix's call). Without it, the profiler section uses output from a run
  Felix allows, or is written as a side section with timer-based measurement as the main path (portable anyway).
- Release builds are unstripped: most of the 11 MB is debug info.

## Review Focus

1. A parallel `stats` gives exactly the same counts as the serial one, for any number of races and any core count
   (including 1, and fewer races than cores).
2. The benchmark measures the work, not an empty loop: results are used (`std.mem.doNotOptimizeAway`), with warm-up
   and several runs, the median reported.
3. The SoA field gives the same race as the AoS one, rider for rider, for the same seed.
4. `--version` prints the version from `build.zig.zon`, in every build mode and every release target.
5. The release workflow builds from a clean checkout (zig-pkg not committed: the SQLite package is fetched).

---

### Task 1: Code steps 64–67

- **64-measuring** — `zig build bench`: `src/bench.zig` runs `simulate` over a fixed set of seeds, warm-up then N
  runs, prints min/median per race using the `Io` clock; results fed to `doNotOptimizeAway`. `-Doptimize` per mode.
  Tests: bench's work function returns the same totals as `countWins`. Page records the table above, the
  benchmark's output, and a profile (perf on Linux; Instruments/VTune named for the others).
- **65-faster** — whatever the profile shows as the hot spot gets fixed first (decided from real output, ruled in
  the ledger), then `countWins` splits the seeds over every core with `Io.Group` + `io.concurrent` (each task its own
  `Tally`, summed at the end; no shared state, no lock). Tests: parallel equals serial for 0, 1, 7 and 500 races;
  under `taskset -c 0` too. Page: the speedup measured, Amdahl in one paragraph, why determinism survives.
- **66-data-oriented** — a big field: `stats --field 10000` races one Compile Pass with 10 000 computer riders. The
  field moves from `[]Rider` to `std.MultiArrayList(Rider)` for the hot loop (hot/cold: names out of the hot data),
  timed before and after. Optional `@Vector` for positions as a side section if measured to help. Ruling rule: if
  SoA doesn't pay, the page shows the numbers and says so, and why (that's the lesson). Tests: same seed, same
  finishing order AoS vs SoA.
- **67-shipping** — `version` in `build.zig.zon` read by build.zig into build options; `tour --version`; release
  step strips (`.strip = true`) and uses ReleaseSafe (why: checks stay on for users) with sizes measured;
  archives named `tour-<version>-<system>`; `.github/workflows/release.yml` builds on a `v*` tag and attaches the
  archives to a GitHub release; README.md for the game (what it is, build, run, play, test). Tests: version string
  matches the zon; CI builds the release step for the three targets.

### Task 2: Guide pages 64–67

`64-measuring.md` (build modes and what each trades, measuring honestly: warm-up, median, the optimiser deleting
work, a profiler and reading its output), `65-making-it-faster.md` (fix the measured hot spot, algorithms before
micro-tuning, every core: splitting independent work, Amdahl, keeping determinism), `66-data-oriented-design.md`
(cache lines and what the CPU fetches, AoS vs SoA, `MultiArrayList`, hot/cold, measured; `@Vector` aside),
`67-shipping-it.md` (versions, ReleaseSafe for users, stripping, cross-compiled archives, a release workflow, a README,
handing over; and what's next: more projects).

### Task 3: Lessons 64–67

Competencies (course.ts): split "I can measure and speed up a program, and ship it" into 64–66 "I can measure a
program and speed it up where it matters" and 67 "I can ship a program for every system". Exercises: 64 benchmark
`Race.step` alone; 65 parallel season standings; 66 SoA for splits; 67 a `--help` from the zon's description.
Stretch (67): the optional raylib renderer from the spec, as an outline only.

### Task 4: Art

public/art/agama-ship.svg: Agama packing the game into a box for three systems.

### Task 5: Check and PR

All checks; the release workflow lives in the step (not this repo's `.github`), so its commands are run locally from
a clean copy of step 67 and the YAML is checked with `actionlint` if available; self-review against the Review Focus;
PR with rulings.
