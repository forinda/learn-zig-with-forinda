---
title: "Zero to Hero in Zig"
description: "Learn Zig 0.17 from zero by building a terminal cycling race, one step at a time."
group: "Welcome"
order: 1
---

# Zero to Hero in Zig

<img class="hero-art" src="/art/agama-rider.svg" alt="Agama, the course's red-headed lizard, racing a road bike in a Zig-orange helmet" width="480" height="360" />

Learn to program in Zig from zero by building one game: **Terminal Tour**, a cycling race in your terminal.
You ride, rivals race you, a breakaway goes up the road, the bunch chases, and you sprint for the line.

```text
 TERMINAL TOUR · Compile Pass · 12.5 km                       km 9.8 / 12.5
 ──────────────────────────────────────────────────────────────────────────
  Break   3 riders                     ▶▶▶
  Bunch  42 riders   +0:24      ▶▶▶▶▶▶▶▶▶▶▶▶▶▶
  You    in the bunch          ▲
 ──────────────────────────────────────────────────────────────────────────
  Power 285 W  ███████████░░░░   Energy ██████████████░░░   Speed 41 km/h
  9.6 km  The chase is on: Team Allocator pull at the front
  [↑↓] power  [space] sprint  [s] sit in  [q] quit
```

No programming experience is needed. The **Guide** teaches each idea and adds it to the game; the **Course**
checks you've got it, with quizzes, a snippet to predict, a bug to fix and the step to build yourself. Every step
of the game is a complete project you can run, so you can start anywhere and never fall behind for good. By the end you'll have written a
real program with a game loop, physics, computer riders with their own plans, saved careers, a C library and
races with your friends over the network.

[Set up Zig →](/start/set-up) · [How the course works](/start/how-it-works)

## The course

<courseMap />

## Projects

After the thirteen parts, the site keeps going: projects that build real software the same way, with concept pages,
complete code for every step, and lessons. Each starts from what the course taught and teaches what's new to it.

- **[A key-value database](/projects/kv-database/01-a-log)**: an append-only log, an index, crash recovery and
  compaction. What goes on inside a database, small enough to read.
- **[A Redis-compatible server](/projects/redis-server/01-resp)**: the protocol `redis-cli` speaks, commands,
  expiring keys, data kept in the database you built, and pipelining, measured against Redis itself.
- **[An interpreter](/projects/interpreter/01-a-lexer)**: `ride`, a small language that looks like Python, for writing
  computer riders' tactics: a lexer, a parser, a checker, a tree-walker and a bytecode machine, then scripts racing
  in Tour.
- **[Version control](/projects/version-control/01-objects)**: `zit`, which keeps history exactly as git does (objects,
  trees, commits, branches, diffs and packfiles) in a `.git` folder git itself reads.
- **[An emulator and a kernel](/projects/emulator-and-kernel/01-a-cpu)**: a RISC-V computer in Zig, then a kernel for
  it written in Zig: instructions, devices, traps, a timer and processes taking turns, checked on QEMU too.
