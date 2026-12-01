---
title: "Dependencies and cross-compiling"
description: "Packages and build.zig.zon: path and URL dependencies, hashes, zig fetch, fingerprints; targets and building for other systems; a release step for three."
group: "The build system"
order: 4
step: 50-deps-and-release
---

# Dependencies and cross-compiling

Two last things a project needs from its build. Code that someone else wrote, kept as a separate piece rather than
pasted in. And the program built for the people who'll run it, on Windows and macOS as well as whatever you're on.
Zig does both from `build.zig` and its partner, `build.zig.zon`.

## Packages

A **package** is a folder with a `build.zig` and a `build.zig.zon`: what you've had all along, from the first step.
The game is a package. So is anything it depends on. `build.zig.zon` says what the package is and what it uses:

```zig
.{
    .name = .tour,
    .version = "0.1.0",
    .minimum_zig_version = "0.17.0",
    .paths = .{ "build.zig", "build.zig.zon", "src", "courses", "tools", "packages" },
    .dependencies = .{
        .bars = .{ .path = "packages/bars" },
    },
    .fingerprint = 0x6ad1f969430a8a84,
}
```

(`.zon` is Zig Object Notation: a Zig struct literal used as a data file.)

| Field | Says |
|---|---|
| `.name`, `.version` | what this package is called, and which version of it this is |
| `.paths` | which files belong to the package (what's copied when someone depends on it) |
| `.dependencies` | other packages this one uses, each by a name you choose |
| `.fingerprint` | a number that identifies this package, whatever its name |

The fingerprint can't be made up. It's chosen once when the package is created (`zig init` writes one), and a new
package without one is told what to use:

```text
error: invalid fingerprint: 0x0; if this is a new or forked package, use this value: 0x2d7b7a71939f4926
```

The suggestion is random, a different one each time you ask. Take one and never change it: it's how a package is
recognised even if it's renamed, and two packages must never share one.

## A dependency's build.zig

The dependency, `packages/bars`, draws text bar charts. Its `build.zig` says what it offers:

```zig
pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    _ = b.addModule("bars", .{ .root_source_file = b.path("src/bars.zig"), .target = target, .optimize = optimize });
}
```

`addModule` (not `createModule`) makes a module **public**: other packages can ask for it by name. The game asks:

```zig
const bars = b.dependency("bars", .{ .target = target, .optimize = optimize }).module("bars");
```

`b.dependency` runs the dependency's `build.zig`, passing it options (the same as `-D` options on the command
line), so `bars` is built for the game's target and mode. `.module("bars")` takes the module it offered, and from
there it's an import like `sim`:

```zig
.imports = &.{ .{ .name = "sim", .module = sim }, .{ .name = "bars", .module = bars } },
```

```text
500 races, 266 punctures
  A    76  ########################
  B    75  ########################
  C    34  ###########
  D    76  ########################
  E    22  #######
  F    50  ################
  G    45  ##############
  H   122  ########################################
```

## Dependencies from the internet

`bars` is a folder in the project: a **path** dependency, which is how you'd split your own code into packages, and
works with no network. Most dependencies are someone else's, published somewhere, and named by **URL and hash**:

```zig
.dependencies = .{
    .something = .{
        .url = "https://example.com/something/archive/v1.2.0.tar.gz",
        .hash = "something-1.2.0-...",
    },
},
```

You don't write those lines by hand. `zig fetch --save <url>` downloads the package, works out its hash, and adds
both to `build.zig.zon`. The hash is of the package's contents, and it's what makes this safe:

- A build downloads the URL and checks the hash. If what comes back isn't **exactly** what was fetched before (the
  file changed, or someone tampered with it), the build stops.
- Packages are kept in a global cache by hash (`~/.cache/zig/p/`), so a dependency is downloaded once, for all your
  projects, and a build with everything cached needs no network.

There's no separate package manager to install, no registry, and no lock file: the hash *is* the lock.

## Targets: building for another system

The other standard option is `-Dtarget`. A **target** is a CPU architecture, an operating system and an ABI (how
programs on it call functions and link): `x86_64-linux`, `x86_64-windows`, `aarch64-macos` (Apple's own chips).

```sh
zig build -Dtarget=x86_64-windows
```

Zig can build for any of its targets from any computer, with nothing extra installed: it carries what each system
needs (its C library headers, its linker) with it. That's **cross-compiling**, and in most languages it's an ordeal.
Here it's an option.

You can build for a system, but not always run what you built there: a Windows `.exe` doesn't run on Linux. For the
game, the code that differs per system (the raw keyboard in [Part 6](/guide/terminal-game/36-reading-keys)) is picked
with `builtin.os.tag`, so the same source builds for all three.

## A release step

Put together, a step that builds the game for three systems in one go:

```zig
const systems = [_]struct { name: []const u8, query: std.Target.Query }{
    .{ .name = "x86_64-linux", .query = .{ .cpu_arch = .x86_64, .os_tag = .linux } },
    .{ .name = "x86_64-windows", .query = .{ .cpu_arch = .x86_64, .os_tag = .windows } },
    .{ .name = "aarch64-macos", .query = .{ .cpu_arch = .aarch64, .os_tag = .macos } },
};
for (systems) |system| {
    const built = addPrograms(b, b.resolveTargetQuery(system.query), .ReleaseSafe, ...);
    const install = b.addInstallArtifact(built.tour, .{
        .dest_dir = .{ .override = .{ .custom = b.fmt("release/{s}", .{system.name}) } },
    });
    release.dependOn(&install.step);
}
```

`addPrograms` is the game's modules and programs, made into a function so it can be called once per system: build
logic is code, so the usual tools (functions, loops) apply. The generator still runs once, for this computer.

```sh
zig build release
```

```text
zig-out/release/aarch64-macos/tour:      Mach-O 64-bit arm64 executable
zig-out/release/x86_64-linux/tour:       ELF 64-bit LSB executable, x86-64, statically linked
zig-out/release/x86_64-windows/tour.exe: PE32+ executable for MS Windows 6.00 (console), x86-64
zig-out/release/x86_64-windows/tour.pdb: MSVC program database ver 7.00
```

Three systems, from one computer, in one command. (The `.pdb` is Windows' debug information, kept beside the `.exe`.)
The Linux build is **statically linked**: it needs nothing installed to run. That matters in the next part, where the
game starts using a C library.

::: tip Try it
Run `zig build release`, then `file zig-out/release/*/*`. If you have a Windows or Mac machine, or a friend with one,
copy the right file over and run it.
:::

## In the game

`packages/bars`, with its own `build.zig` and `build.zig.zon`:

<<< @/code/steps/50-deps-and-release/packages/bars/src/bars.zig#bar

The game's `build.zig` uses it, builds both programs through one function, and adds the release step:

<<< @/code/steps/50-deps-and-release/build.zig#dependency

<<< @/code/steps/50-deps-and-release/build.zig#programs

<<< @/code/steps/50-deps-and-release/build.zig#release

`zig build test` now runs five test programs: the game's, the rules', the stats tool's, the generator's, and the
package's.

The game's files (`packages/bars/` is new; `build.zig`, `build.zig.zon` and `stats.zig` changed):

::: code-group
<<< @/code/steps/50-deps-and-release/build.zig [build.zig]
<<< @/code/steps/50-deps-and-release/build.zig.zon [build.zig.zon]
<<< @/code/steps/50-deps-and-release/packages/bars/build.zig [packages/bars/build.zig]
<<< @/code/steps/50-deps-and-release/packages/bars/build.zig.zon [packages/bars/build.zig.zon]
<<< @/code/steps/50-deps-and-release/packages/bars/src/bars.zig [packages/bars/src/bars.zig]
<<< @/code/steps/50-deps-and-release/src/stats.zig [stats.zig]
<<< @/code/steps/50-deps-and-release/tools/gen_courses.zig [tools/gen_courses.zig]
<<< @/code/steps/50-deps-and-release/src/main.zig [main.zig]
<<< @/code/steps/50-deps-and-release/src/help.txt [help.txt]
<<< @/code/steps/50-deps-and-release/src/sim/root.zig [sim/root.zig]
<<< @/code/steps/50-deps-and-release/src/sim/course_files.zig [sim/course_files.zig]
<<< @/code/steps/50-deps-and-release/src/sim/course_format.zig [sim/course_format.zig]
<<< @/code/steps/50-deps-and-release/src/sim/sim.zig [sim/sim.zig]
<<< @/code/steps/50-deps-and-release/src/sim/race.zig [sim/race.zig]
<<< @/code/steps/50-deps-and-release/src/sim/course.zig [sim/course.zig]
<<< @/code/steps/50-deps-and-release/src/sim/best.zig [sim/best.zig]
<<< @/code/steps/50-deps-and-release/src/sim/save.zig [sim/save.zig]
<<< @/code/steps/50-deps-and-release/src/sim/season.zig [sim/season.zig]
<<< @/code/steps/50-deps-and-release/src/sim/field.zig [sim/field.zig]
<<< @/code/steps/50-deps-and-release/src/sim/text.zig [sim/text.zig]
<<< @/code/steps/50-deps-and-release/src/sim/map.zig [sim/map.zig]
<<< @/code/steps/50-deps-and-release/src/loop.zig [loop.zig]
<<< @/code/steps/50-deps-and-release/src/keys.zig [keys.zig]
<<< @/code/steps/50-deps-and-release/src/terminal.zig [terminal.zig]
<<< @/code/steps/50-deps-and-release/src/screen.zig [screen.zig]
<<< @/code/steps/50-deps-and-release/src/road.zig [road.zig]
<<< @/code/steps/50-deps-and-release/src/input.zig [input.zig]
:::

<details>
<summary>What changed since the last step, as a diff</summary>

Lines starting with `+` were added, `-` removed. Only for comparing: copy the files above.

<<< @/code/diffs/50-deps-and-release.diff

</details>

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/build-system/50-dependencies-and-cross-compiling) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
