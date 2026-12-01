# Part 9: The Build System Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (Felix: in-session, no subagents). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `build.zig` grows from four lines into a project description: options, a check step, two programs sharing a
module, files embedded and generated at build time, a dependency, and release builds for three systems. Light: the
game's behaviour barely changes; what changes is how it's built.

**Architecture:** As Parts 6–8: guide pages `src/pages/guide/build-system/47-..50-*.md`, lessons
`src/pages/learn/build-system/47-..50-*.md` (Stretch in 50), code steps `code/steps/47-..50-`. Steps may now hold
`tools/` and `packages/` folders; `diff-steps` includes them.

**Spec:** docs/superpowers/specs/2026-11-28-course-design.md (Part 10 in the original numbering: "The build system";
"lightweight game"; "more projects after the course").

## Global Constraints

- Zig 0.17.0; `check-steps` passes on three systems; every page snippet and output run for real.
- `zig build`, `zig build run` and `zig build test` keep working in every step, from the step's folder.
- Zig blocks ≤ 15 lines; no AI attribution.

## Verified 0.17 facts (planning probe)

- `b.addOptions()` + `options.addOption(?u64, "seed", b.option(u64, "seed", "..."))`, `mod.addOptions("build_options",
  options)`; `zig build run -Dseed=42` → `build_options.seed == 42`.
- A second `addExecutable` sharing a module via `.imports = &.{.{ .name = "sim", .module = sim }}`.
- A host-built generator: `b.addRunArtifact(gen)`, `run.addOutputFileArg("table.zig")` → a `LazyPath`, imported with
  `mod.addAnonymousImport("table", .{ .root_source_file = table })`.
- `mod.addAnonymousImport("compile-pass.txt", .{ .root_source_file = b.path("courses/compile-pass.txt") })` lets
  `@embedFile("compile-pass.txt")` reach a file outside `src`.
- Path dependency: `.dependencies = .{ .bars = .{ .path = "packages/bars" } }`, `b.dependency("bars", .{}).module(...)`;
  each package needs its own `.fingerprint` (0 is refused; the error suggests one).
- `-Dtarget=x86_64-windows` → `tour.exe` (PE32+), `-Dtarget=aarch64-macos` → Mach-O arm64, from Linux.

## Review Focus

1. A fresh clone: `zig build` with no options and no network works (the dependency is a path, nothing to fetch).
2. Adding a course file to `courses/` rebuilds the generated list (the generator's input folder is declared, so the
   cache notices).
3. `-Dseed` absent means a random season, as before; present means the same season every run.
4. `zig build release` builds all three systems and puts each in its own folder; a failure in one is reported.
5. `zig build check` compiles everything (game, stats, tests) without installing: the editor's quick check.

---

### Task 1: Code steps 47–50

- **47-build-options** — `-Dseed=<n>` (the season's seed, built in; the seed question is skipped when it's set),
  `zig build check` (compile game and tests, install nothing). Tests: unchanged (options are build-time).
- **48-modules** — the rules become a `sim` module (course, race, field, road, season, text, sim, course_format,
  save, best files) and the terminal game imports it by name; a second program, `stats`: `zig build stats -- 500`
  simulates 500 seeds and prints each rider's wins. Tests run for both modules.
- **49-embed-and-generate** — `src/help.txt` embedded with `@embedFile` (the game's `--help`); the built-in courses
  generated at build time by `tools/gen_courses.zig` from `courses/` (the multi-line strings in `course.zig` go).
  Tests: the generated list has the two courses; `--help` text present.
- **50-deps-and-release** — `packages/bars`, a small package (a text bar chart), a path dependency the `stats` tool
  uses; `zig build release` builds ReleaseSafe for x86_64-linux, x86_64-windows and aarch64-macos into
  `zig-out/release/<target>/`. Tests: the package's own tests run from the project.

### Task 2: Guide pages 47–50

`47-how-zig-build-works.md` (the build graph, steps, artifacts, `run`/`test`/`install`, optimize modes, options, the
cache), `48-modules-and-programs.md` (modules and imports by name, several executables, what goes where),
`49-embedding-and-generating.md` (`@embedFile`, anonymous imports, build-time generators and their inputs),
`50-dependencies-and-cross-compiling.md` (`build.zig.zon`, path vs URL dependencies, `zig fetch --save`, hashes,
fingerprints, targets, custom steps).

### Task 3: Lessons 47–50

Competencies: 47–49 "I can describe a project in build.zig with several programs and modules"; 50 "I can add a
dependency and build for another operating system". Exercises: 47 a `-Dlog` flag that prints each race's events; 48 a
third program, `replay`, that replays one seed; 49 generate a table of gradient-to-speed factors at build time; 50 a
`zig build dist` step that copies `courses/` next to each release. Stretch (50): make `sim` a package
of its own that `stats` and the game both depend on.

### Task 4: Art

public/art/agama-build.svg: Agama with a spanner beside a stack of build blocks.

### Task 5: Check and PR

All checks; self-review against the Review Focus; PR with rulings.
