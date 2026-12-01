# Zero to Hero in Zig

A free course that teaches [Zig](https://ziglang.org) by building one program from the first line to a release:
**Tour**, a cycling race in your terminal. It grows from `zig init` into a game with computer riders, saves and
courses on disk, a SQLite leaderboard, its own TCP, HTTP, WebSocket and Socket.IO servers, a page that watches races
live in the browser, and releases for Linux, Windows and macOS.

**Read it at [forinda.github.io/learn-zig-with-forinda](https://forinda.github.io/learn-zig-with-forinda/).**

<img src="public/art/agama-hello.svg" alt="Agama, the course's lizard, waving" width="240" />

## How it works

Every topic has two sides:

- **The Guide** teaches a concept: what it is, every variation of it with examples that were run, and when to use
  which. It ends with *In the game*: where the concept lands in Tour, with the code.
- **The Course** checks you understood it: quizzes, a snippet to predict, a real compiler error to fix, and the step
  to build yourself.

Each step of the game is a complete project in [`code/steps/`](code/steps), from `01-hello` to `67-shipping`. Copy one,
run `zig build test`, and it works. Every snippet, error message and timing on the site was produced by real code
with Zig 0.17.0, and CI builds and tests every step on Linux, macOS and Windows.

## The parts

1. **Start**: Install Zig, write your first program, build, run and test it, and learn to read the compiler.
2. **Basics**: Values, types, decisions, loops, functions, arrays, slices and text: a rider moving along a road.
3. **Structure**: Structs, enums, unions, optionals and errors: the rider, the course and the race as types.
4. **Memory**: Talking to the terminal, the stack and the heap, allocators, defer and errdefer, lists and maps: a game that listens, with a field that grows.
5. **Data structures and algorithms**: Ring buffers, queues, sorting, searching, prefix sums, bit sets, text search, edit distance, tries, graphs and topological sort, each where the race needs it.
6. **A terminal game**: Files and pointers, escape codes, keys as they are pressed and a fixed-timestep loop: the race becomes playable.
7. **Chance and computer riders**: Seeded randomness and computer riders that choose for themselves, kept small: a race that differs each time, and can be replayed.
8. **File I/O**: Files, readers and writers, JSON, versions and migrations, safe writes: a career that persists.
9. **The build system**: build.zig, options, several programs, modules, generated files, dependencies and cross-compiling.
10. **C libraries**: Call C from Zig, link and compile C code, and wrap a C API: results and records in SQLite.
11. **Networking**: TCP connections, many clients at once with std.Io, HTTP by hand and with std.http, and WebSocket frames bit by bit.
12. **Socket.IO and a web server**: Engine.IO and Socket.IO built in Zig, served by a web server of your own: the race, live, in a browser.
13. **Shipping**: Profiling, making it faster where it matters, release builds for every system, and handing it over.

After the parts come projects, built the same way: first **a key-value database** (a log, an index, crash recovery
and compaction), then **a Redis-compatible server** that real `redis-cli` and `redis-benchmark` talk to, then **an
interpreter** for `ride`, a Python-looking language for computer riders' tactics, then **version control**: `zit`, which keeps
history in a `.git` folder exactly as git does, then **an emulator and a kernel**: a RISC-V computer and the
kernel that runs on it, both in Zig.

## Running a step

You need Zig **0.17.0** ([download](https://ziglang.org/download/)).

```sh
cd code/steps/67-shipping
zig build run      # play
zig build test     # its tests
```

## Working on the site

The site is built with [clarusjs](https://www.npmjs.com/package/clarusjs). You need Node 24 and pnpm.

```sh
pnpm install
pnpm dev           # the site, locally
pnpm test          # page rules and script tests
pnpm check         # templates and frontmatter
pnpm steps         # build and test every step (or: pnpm steps 42 for the ones matching)
pnpm diffs         # regenerate each step's "what changed" diff
```

| Folder | Holds |
|---|---|
| `src/pages/guide/` | the Guide's pages, one folder per part |
| `src/pages/projects/` | the projects' pages, one folder per project |
| `src/pages/learn/` | the Course's lessons, the same names |
| `src/course.ts` | the parts and projects, in order, and the "I can" competencies |
| `code/steps/` | every step of the game, complete |
| `code/projects/<name>/steps/` | every step of each project, complete (its diffs in `code/projects/<name>/diffs/`) |
| `code/diffs/` | generated: what changed from each step to the next |
| `public/art/` | Agama, the course's mascot, hand-drawn SVG |
| `scripts/` | checking steps, generating diffs, carrying a fix through later steps |
| `docs/superpowers/` | the course's design and the plan for each part |

See [CONTRIBUTING.md](CONTRIBUTING.md) to fix something or add to it.

## License

- **Code** (everything in `code/`, `scripts/`, `tests/` and the site's own source) is under the
  [GNU Affero General Public License v3.0 or later](LICENSE). You may use, copy and change it, but anything you
  distribute (or run as a service for others) that is built from it must be released under the same license, with
  its source, and must keep the copyright and license notices.
- **Written content and art** (the Guide and Course pages in `src/pages/`, and the images in `public/`) are under
  [Creative Commons Attribution-ShareAlike 4.0](LICENSE-CONTENT). You may share and adapt them, as long as you credit
  *Zero to Hero in Zig by Felix Orinda*, link to this repository, say what you changed, and share your version under
  the same license.

Copyright © 2026 Felix Orinda.
