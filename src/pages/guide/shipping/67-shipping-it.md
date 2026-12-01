---
title: "Shipping it"
description: "A version number kept in one place, choosing the mode to ship, stripping, releases for three systems from one machine, a workflow that publishes them from a tag, a README, and handing a project over."
group: "Shipping"
order: 4
step: 67-shipping
---

# Shipping it

A program on your computer is a project. A program someone else can download, run and understand is a product. The
gap between them is this page: a version, the right build, archives for each system, a way to publish them that
doesn't depend on remembering the steps, and a README.

## One version, in one place

`build.zig.zon` already has a `.version`: `"0.1.0"`. Versions like this are **semantic versioning**:
major.minor.patch. Fix a bug, raise the patch (0.1.1); add something, the minor (0.2.0); change something people
rely on (a save file the old game can't read), the major. Before 1.0.0, anything may still change.

The version should be written once. `build.zig` imports its own `build.zig.zon` (it's Zig data, so `@import`
reads it) and passes the version to the program as a build option, like `-Dseed` in [step 47](/guide/build-system/47-how-zig-build-works):

<<< @/code/steps/67-shipping/build.zig#version

<<< @/code/steps/67-shipping/src/main.zig#version

```text
$ zig build run -- --version
tour 0.1.0
```

A test parses it with `std.SemanticVersion.parse`, so a typo in the zon fails the build's tests, not a user.

## Which mode to ship

[Measuring](/guide/shipping/64-measuring) listed the modes. For a game other people run, **ReleaseSafe**. After
[Making it faster](/guide/shipping/65-making-it-faster) it's within a few microseconds of ReleaseFast, and it keeps the
safety checks. If there's a bug a test missed, the player gets a panic that names it, instead of a race that goes
quietly wrong or a save file written with nonsense. A wrong answer is worse than a crash, because nobody notices it.

ReleaseFast is for code where the speed has been measured to matter and the checks have been measured to cost.
Zig lets you choose per block, too: `@setRuntimeSafety(false)` inside one hot function, with the rest checked.

## Stripping

The release step from [Part 9](/guide/build-system/50-dependencies-and-cross-compiling) built the game for three systems. Its Linux build was
11.9 MB, and most of that is debug info: the tables that turn an address into a file and line for profilers and stack
traces. A player doesn't need them. `strip` leaves them out:

```zig
built.tour.root_module.strip = true; // no debug info: a player doesn't need it, and it's most of the size
```

| System | Before | Stripped |
|---|---|---|
| x86_64-linux | 11.9 MB | 2.3 MB |
| x86_64-windows | 2.7 MB (and a 6.6 MB `tour.pdb` beside it) | 2.4 MB |
| aarch64-macos | 2.4 MB | 2.0 MB |

Windows and macOS already kept most debug info in a separate file; Linux puts it inside the program. The cost: a
panic in a stripped build prints addresses, not file names and lines. Keep an unstripped build of each release if you
want to read crash reports from users.

## A folder for each system

Each system's release is a folder: the program, the courses it reads, and the README:

<<< @/code/steps/67-shipping/build.zig#release-folder

```text
zig-out/release/tour-0.1.0-x86_64-linux/README.md
zig-out/release/tour-0.1.0-x86_64-linux/courses
zig-out/release/tour-0.1.0-x86_64-linux/tour
```

All three are built on one Linux machine: Zig cross-compiles, with no other toolchain installed. And `file` shows
what came out:

```text
tour-0.1.0-aarch64-macos/tour:      Mach-O 64-bit arm64 executable, flags:<NOUNDEFS|DYLDLINK|TWOLEVEL|NO_REEXPORTED_DYLIBS|PIE|HAS_TLV_DESCRIPTORS>
tour-0.1.0-x86_64-linux/tour:       ELF 64-bit LSB executable, x86-64, version 1 (SYSV), statically linked, stripped
tour-0.1.0-x86_64-windows/tour.exe: PE32+ executable for MS Windows 6.00 (console), x86-64, 7 sections
```

"Statically linked": the Linux build carries its own C library (musl, compiled from source by Zig), so it runs on any
Linux of that architecture, whatever its distribution has installed. SQLite is inside it too, from Part 10.

## Released by a tag

Releasing by hand is a list of steps, and lists get skipped. A **workflow** in `.github/workflows/` makes GitHub do
it: when you push a tag like `v0.1.0`, a machine checks out that commit, checks the tag matches the version, tests,
builds, packs each folder (`.tar.gz`, or `.zip` for Windows), and creates a release with the archives attached:

<<< @/code/steps/67-shipping/.github/workflows/release.yml

```sh
git tag v0.1.0
git push origin v0.1.0
```

The tag check is there because the two can drift: tag `v0.2.0` with the zon still saying 0.1.0, and the job stops
before anything is published:

```text
tag v0.2.0, but build.zig.zon says tour 0.1.0
```

Packed, the three archives were 1.1 MB (Linux), 1.1 MB (Windows) and 1.0 MB (macOS). This course's own repository
doesn't run this workflow (GitHub only runs workflows from the repository's top folder). Copy it to the top of your
own game's repository and it will.

::: info Unsigned programs
macOS and Windows warn about programs downloaded from the internet that aren't **signed** with a developer
certificate. On macOS, `xattr -d com.apple.quarantine tour` (or right-click, Open) lets it run; on Windows,
SmartScreen's "More info, Run anyway". Signing needs a paid certificate from Apple or a certificate authority, and is
the next step for a program with many users.
:::

## A README

The README is the first thing anyone reads, and often the only thing. The game's says what it is, how to run a
download, the keys, where its files go, and how to build it from source:

<<< @/code/steps/67-shipping/README.md

It's short, and every command in it was run. It's in the archive, next to the program, because people who download
a release never see the repository.

## Handing it over

A project someone else can pick up has a few more files at its top:

- **A license.** Without one, nobody else may legally use, copy or change the code, however public it is. Pick one
  on purpose: permissive ones (MIT, Apache-2.0) let anyone do anything with credit; copyleft ones (GPL, AGPL) require
  that what's built from it is shared under the same terms.
- **How to contribute** (`CONTRIBUTING.md`): how to build, how to run the tests, what a good change looks like.
- **What changed** (`CHANGELOG.md`), or release notes: `--generate-notes` above writes them from the merged pull
  requests.
- **Tests that run on every change**, on every system, like this course's own CI. They're how a stranger can change
  your code without fear, and how you can accept their change without fear either.

## What you built

Over thirteen parts, from `zig init`:

- a race simulation with riders, courses, chance and computer opponents (Parts 1–7);
- files, a JSON save, a binary format and a lexer (Part 8);
- a build with modules, generated code and releases for three systems (Part 9);
- SQLite, compiled from C and wrapped in Zig (Part 10);
- TCP, HTTP and WebSocket servers, written from the bytes up (Part 11);
- a Socket.IO server the official client talks to (Part 12);
- and the program measured, made faster where it mattered, and shipped (Part 13).

That's the course. It isn't the end of the site: more projects follow, each built the same way, each starting from
what you know now and teaching what's new to it.

::: tip Try it
Change the version in `build.zig.zon` to `0.2.0`, run `zig build release`, and look at the folder names. Then run
the Linux (or your system's) `tour --version` from inside its folder.
:::

## In the game

The game's files (`build.zig`, `main.zig` and `help.txt` changed; `README.md` and the workflow are new):

::: code-group
<<< @/code/steps/67-shipping/build.zig [build.zig]
<<< @/code/steps/67-shipping/src/main.zig [main.zig]
<<< @/code/steps/67-shipping/README.md [README.md]
<<< @/code/steps/67-shipping/.github/workflows/release.yml [.github/workflows/release.yml]
<<< @/code/steps/67-shipping/src/help.txt [help.txt]
<<< @/code/steps/67-shipping/src/bench.zig [bench.zig]
<<< @/code/steps/67-shipping/src/board/events.zig [board/events.zig]
<<< @/code/steps/67-shipping/src/board/http.zig [board/http.zig]
<<< @/code/steps/67-shipping/src/board/main.zig [board/main.zig]
<<< @/code/steps/67-shipping/src/board/protocol.zig [board/protocol.zig]
<<< @/code/steps/67-shipping/src/board/races.zig [board/races.zig]
<<< @/code/steps/67-shipping/src/board/sio/engine.zig [board/sio/engine.zig]
<<< @/code/steps/67-shipping/src/board/sio/hub.zig [board/sio/hub.zig]
<<< @/code/steps/67-shipping/src/board/sio/packet.zig [board/sio/packet.zig]
<<< @/code/steps/67-shipping/src/board/sio/socket.zig [board/sio/socket.zig]
<<< @/code/steps/67-shipping/src/board/web.zig [board/web.zig]
<<< @/code/steps/67-shipping/src/board/ws.zig [board/ws.zig]
<<< @/code/steps/67-shipping/src/c/c.h [c/c.h]
<<< @/code/steps/67-shipping/src/c/pace.c [c/pace.c]
<<< @/code/steps/67-shipping/src/c/pace.h [c/pace.h]
<<< @/code/steps/67-shipping/src/input.zig [input.zig]
<<< @/code/steps/67-shipping/src/keys.zig [keys.zig]
<<< @/code/steps/67-shipping/src/layout.zig [layout.zig]
<<< @/code/steps/67-shipping/src/loop.zig [loop.zig]
<<< @/code/steps/67-shipping/src/net/ip.zig [net/ip.zig]
<<< @/code/steps/67-shipping/src/netinfo.zig [netinfo.zig]
<<< @/code/steps/67-shipping/src/road.zig [road.zig]
<<< @/code/steps/67-shipping/src/screen.zig [screen.zig]
<<< @/code/steps/67-shipping/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/67-shipping/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/67-shipping/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/67-shipping/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/67-shipping/src/sim/db.zig [sim/db.zig]
<<< @/code/steps/67-shipping/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/67-shipping/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/67-shipping/src/sim/pace.zig [sim/pace.zig]
<<< @/code/steps/67-shipping/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/67-shipping/src/sim/results.zig [sim/results.zig]
<<< @/code/steps/67-shipping/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/67-shipping/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/67-shipping/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/67-shipping/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/67-shipping/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/67-shipping/src/stats.zig [stats.zig]
<<< @/code/steps/67-shipping/src/terminal.zig [terminal.zig]
<<< @/code/steps/67-shipping/tools/gen_courses.zig [tools/gen_courses.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/67-shipping.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/shipping/67-shipping-it) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
