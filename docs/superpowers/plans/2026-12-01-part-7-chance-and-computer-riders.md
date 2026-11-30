# Part 7: Chance and Computer Riders Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (Felix: in-session, no subagents). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A light part (Felix, 2026-12-01: keep the game small, no Fornai logic): the race stops being the same every
time, and the other riders start making choices, while staying testable. Four steps: seeded randomness, chance
events, computer riders with simple rules, and testing a random game.

**Architecture:** As Part 6: guide pages `src/pages/guide/chance-and-computer-riders/39-..42-*.md`, lessons
`src/pages/learn/chance-and-computer-riders/39-..42-*.md` (Stretch in 42), code steps `code/steps/39-..42-`, files as a
code group. **Each step adds well under 150 lines of game code**; the concept is taught with small standalone
examples on the page.

**Spec:** docs/superpowers/specs/2026-11-28-course-design.md ("a lightweight game; Parts 7 and 8 merge").

## Global Constraints

- Zig 0.17.0; `check-steps` on Linux, macOS, Windows (no terminal: one race, defaults).
- Randomness is always seeded and the seed is printed, so any race can be replayed; tests use fixed seeds.
- No physics model, no drafting, no groups, no race director.
- Every snippet and output real; Zig blocks ≤ 15 lines; no AI attribution.

## Verified 0.17 facts (planning probe)

- `var prng: std.Random.DefaultPrng = .init(seed); const r = prng.random();` then `r.float(f64)`,
  `r.intRangeAtMost(u8, 1, 6)`, `r.shuffle(u8, &items)`, `r.weightedIndex(u32, &.{ 1, 1, 8 })`; the same seed gives
  the same sequence (seed 42: `0.926 3 DBAC 2`, twice).
- A fresh seed: `var bytes: [8]u8 = undefined; io.random(&bytes); std.mem.readInt(u64, &bytes, .little)`.
- `std.testing.fuzz` exists (`zig build test --fuzz`); the part mentions it, and tests many seeds in a loop instead.

## Review Focus

1. Same seed, same race: a test runs a race twice with one seed and compares every result.
2. Different seeds really differ: over 200 seeds, no rider wins more than 60% of races.
3. With no terminal and no input, the game still finishes (the seed is random, so the output differs run to run;
   `check-steps` only needs it to finish and print).
4. Computer riders' rules never take a rider below 0 energy or past effort 1..5.

---

### Task 1: Code steps 39–42

- **39-seeded-random** — form of the day: each race, each rider's speeds scale by a random factor in 0.96..1.04
  (`Race.applyForm(r: std.Random)`); `main` makes a seed (`io.random`) or takes one typed at a new question ("Seed?
  (Enter for a random one)"), prints `seed 123456`, and races with it. Tests: one seed, one race (twice); two seeds,
  different form; form stays within its range.
- **40-chance-events** — punctures: each step, each rider has a small chance (1 in 3000 per second) of a puncture, losing
  20 s (`Rider.stopped_s`); an `Event.puncture` in the feed and commentary. Tests: with a seed that punctures, the
  rider loses ground and is reported once; the rate over many steps is near the chance (within a tolerance).
- **41-computer-riders** — every rider but you picks its effort each step with a few rules, as a small state machine:
  `Plan = enum { steady, attack, recover }`; attack on a climb or in the last km when energy is above 50 (on a climb,
  only some riders, chosen by the seeded random), recover when energy drops below 20, otherwise steady.
  Tests: each rule in isolation; energy and effort stay in range over a whole race; the same seed gives the same
  attacks.
- **42-many-seeds** — testing a random game: 200 seeds in a test (every race finishes, a winner every time, no
  rider wins more than 60%, punctures happen about as often as they should); a `--seed`-free replay (the typed seed);
  `std.testing.fuzz` in a paragraph. Stretch: a daily race, seeded by the date.

### Task 2: Guide pages 39–42

`39-seeded-randomness.md` (pseudo-random generators, seeds, `std.Random`, ranges, shuffle, weighted choice,
where a seed comes from, replaying), `40-chance-events.md` (probability per step, rare events, the rate measured,
tuning), `41-computer-riders.md` (rules and a state machine, why simple rules look clever, keeping the player
special), `42-testing-a-random-game.md` (fixed seeds, many seeds, properties instead of exact answers, fuzzing).

### Task 3: Lessons 39–42

Competencies: 39, 40, 42 "I can use seeded randomness and still test my program"; 41 "I can give computer riders
simple rules to decide what to do". Exercises: 39 a shuffled start order; 40 a second kind of event (a gust: everyone
×0.95 for 30 s); 41 a "follow" plan (match the effort of the rider just ahead); 42 a test that the player's puncture
rate is the same as everyone's.

### Task 4: Art

public/art/agama-chance.svg: Agama rolling a die beside the road.

### Task 5: Check and PR

All checks; self-review against the Review Focus; PR with rulings.
