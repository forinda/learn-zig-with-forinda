<div align="center">

<img src="public/logo.svg" alt="" width="64" height="64" />

# Tutme

**Hard things, built from scratch.**

Free education on the parts of computing that are usually taken on trust: you build each one and check it with
numbers. Zig 0.17 is the language throughout, learned on the way by building **Tour**, a cycling race in your
terminal. Then a Redis server, an interpreter, a CPU emulator and a kernel, version control, a key-value database;
the maths behind graphics; and artificial intelligence from a first formula to a language model that writes stories.

[**Start the course**](https://tutme.forinda.org/) &nbsp;·&nbsp;
[What you can build in Zig](https://tutme.forinda.org/zig) &nbsp;·&nbsp;
[How it works](https://tutme.forinda.org/start/how-it-works) &nbsp;·&nbsp;
[Set up Zig](https://tutme.forinda.org/start/set-up) &nbsp;·&nbsp;
[Your progress](https://tutme.forinda.org/learn/progress)

[![CI](https://github.com/forinda/tutme/actions/workflows/ci.yml/badge.svg)](https://github.com/forinda/tutme/actions/workflows/ci.yml)
[![Pages](https://github.com/forinda/tutme/actions/workflows/pages.yml/badge.svg)](https://github.com/forinda/tutme/actions/workflows/pages.yml)
![Zig 0.17.0](https://img.shields.io/badge/zig-0.17.0-2f6fe0?style=flat-square)
![67 steps](https://img.shields.io/badge/steps-67-f8682f?style=flat-square)
![Built with clarusjs](https://img.shields.io/badge/built_with-clarusjs-172137?style=flat-square)

<a href="https://tutme.forinda.org/"><img src=".github/assets/demo.gif" alt="The course site: the home page prints Tour's race screen as Agama rides in, scrolls to the Guide and the Course side by side and the route of 13 parts, then opens the Loops page, follows Check yourself to its lesson and answers a quiz" width="100%" /></a>

</div>

## What you build

Tour grows from `zig init` into a game with computer riders that choose for themselves, saves and courses on disk, a
SQLite leaderboard, its own TCP, HTTP, WebSocket and Socket.IO servers, a page that watches races live in the
browser, and releases for Linux, Windows and macOS.

```text
 TERMINAL TOUR · Compile Pass · 12.5 km                       km 9.8 / 12.5
 ──────────────────────────────────────────────────────────────────────────
  Break   3 riders                     ▶▶▶
  Bunch  42 riders   +0:24      ▶▶▶▶▶▶▶▶▶▶▶▶▶▶
  You    in the bunch          ▲
 ──────────────────────────────────────────────────────────────────────────
  Power 285 W  ███████████░░░░   Energy ██████████████░░░   Speed 41 km/h
```

## How it works

Every topic has two sides, with the same name:

- **The Guide** teaches a concept: what it is, every variation of it with examples that were run, and when to use
  which. It ends with *In the game*: where the concept lands in Tour, with the code.
- **The Course** checks you understood it, one step at a time: quizzes (**Recall**), a snippet to **Predict**, a
  real compiler error to **Fix**, and the step to **Build** yourself, checked by `zig build test`. Progress and XP stay
  in your browser.

<img src=".github/assets/guide.png" alt="The Loops page of the Guide in dark mode: the sidebar of parts, where you are in Part 2 with a link to check yourself in the Course, and a code example" width="100%" />

<img src=".github/assets/lesson.png" alt="The Loops lesson in dark mode: the path through the Course on the left, a quiz in the middle and the step's progress in the header" width="100%" />

Each step of the game is a complete project in [`code/steps/`](code/steps), from `01-hello` to `67-shipping`. Copy
one, run `zig build test`, and it passes. **Every snippet, error message and timing on the site was produced by real
code with Zig 0.17.0, and CI builds and tests every step on Linux, macOS and Windows.**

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

After the finish come seven projects, built the same way:

| Project | What you build |
|---|---|
| [A key-value database](https://tutme.forinda.org/projects/kv-database/01-a-log) | A log, an index, crash recovery and compaction |
| [A Redis-compatible server](https://tutme.forinda.org/projects/redis-server/01-resp) | A server real `redis-cli` and `redis-benchmark` talk to |
| [An interpreter](https://tutme.forinda.org/projects/interpreter/01-a-lexer) | `ride`, a Python-looking language for computer riders' tactics |
| [Version control](https://tutme.forinda.org/projects/version-control/01-objects) | `zit`, which keeps history in a `.git` folder exactly as git does |
| [An emulator and a kernel](https://tutme.forinda.org/projects/emulator-and-kernel/01-a-cpu) | A RISC-V computer and the kernel that runs on it, both in Zig |
| [A neural network](https://tutme.forinda.org/projects/neural-network/01-a-neuron) | The mathematics from scratch, arrays and tables like NumPy's and pandas', and a network that tags words and writes sentences |

Beside the course stands **[Maths for graphics](https://tutme.forinda.org/maths/angles/01-distance)**: distance,
angles, sine and cosine, directions, waves, turning, vectors, collisions, matrices, motion, colour, 3D pictures, pixel art, image processing and the terminal, with figures to play with and a Zig program that draws what you learn.

**[AI from scratch](https://tutme.forinda.org/ai/maths-for-ai/01-functions-and-graphs)** runs beside it: nine stages
and 45 steps, from a function on paper to a language model of your own, in Zig, with no library. The maths, the
statistics, a network that learns, words and tokenizers, attention, a transformer trained for ten hours on one
desktop, and then the work of making it an assistant: fine-tuning, LoRA, preferences, four-bit weights, and judging
answers. Every number on those pages came out of a run, including the ones that did not go the way they were meant
to — [what the training taught](https://tutme.forinda.org/ai/assistant/notes) collects those.

## Run a step

You need Zig **0.17.0** ([download](https://ziglang.org/download/)).

```sh
git clone https://github.com/forinda/tutme.git
cd tutme/code/steps/67-shipping
zig build run      # play
zig build test     # its tests
```

## Run the site locally

The site is built with [clarusjs](https://www.npmjs.com/package/clarusjs) and
[`@clarusjs/theme-docs`](https://www.npmjs.com/package/@clarusjs/theme-docs). You need Node 24 and pnpm.

```sh
pnpm install
pnpm dev           # http://localhost:5173
```

| Command | What it does |
|---|---|
| `pnpm dev` | The site with hot reload |
| `pnpm test` | Page rules (every Guide page has its lesson, every lesson its quizzes) and script tests |
| `pnpm check` | Templates, frontmatter and types (strict) |
| `pnpm format:check` | Formatting, as CI runs it (`pnpm format` fixes it) |
| `pnpm steps` | Build and test every step (`pnpm steps 42` for the ones matching) |
| `pnpm diffs` | Regenerate each step's "what changed" diff |
| `pnpm build` | The static site, into `dist/client`, served from the root of tutme.forinda.org |

The look (Agama's cobalt and orange, Geist, the road and its kilometre stones) is written down on the
[Brand](https://tutme.forinda.org/start/brand) page.

## Contributing

Fixes are welcome at any size: a typo, a wrong output, a confusing sentence, a bug in a step. For a new page, a new
project or a change to how a part teaches, open an issue first. [CONTRIBUTING.md](CONTRIBUTING.md) covers the ground
rules (everything is run, steps are complete projects, a fix flows forward), carrying a fix through later steps,
writing a page, and the checks to run before a pull request.

## License

- **Code** (everything in `code/`, `scripts/`, `tests/` and the site's own source) is under the
  [GNU Affero General Public License v3.0 or later](LICENSE). You may use, copy and change it, but anything you
  distribute (or run as a service for others) that is built from it must be released under the same license, with
  its source, and must keep the copyright and license notices.
- **Written content and art** (the Guide and Course pages in `src/pages/`, and the images in `public/`) are under
  [Creative Commons Attribution-ShareAlike 4.0](LICENSE-CONTENT). You may share and adapt them, as long as you credit
  *Tutme by Felix Orinda*, link to this repository, say what you changed, and share your version under
  the same license.

Copyright © 2026 Felix Orinda.
