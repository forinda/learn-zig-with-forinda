---
title: "Dependencies and cross-compiling"
description: "Check your understanding of packages, build.zig.zon, hashes and fingerprints, targets, and a release step."
group: "The build system"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 50-deps-and-release
competency: "I can add a dependency and build for another operating system"
---

# Dependencies and cross-compiling

**Read first:** [Dependencies and cross-compiling](/guide/build-system/50-dependencies-and-cross-compiling) in the
Guide. This lesson checks you understood it.

## Recall

::: quiz What does a dependency's .hash protect against?
- [ ] Downloading the same package twice
- [x] Getting different contents than were fetched before: if the download doesn't match the hash exactly, the build stops
- [ ] Two packages with the same name
- [ ] Building on the wrong Zig version

The hash is of the contents, and it's also how the global cache finds a package without the network.
:::

::: quiz Why does the package's build.zig use addModule rather than createModule?
- [ ] addModule is faster
- [ ] createModule is only for executables
- [x] addModule makes the module public: other packages can ask for it by name with dependency(...).module("bars")
- [ ] They're the same

`createModule` makes a module for this package's own use.
:::

## Predict

```zig
const windows = b.resolveTargetQuery(.{ .cpu_arch = .x86_64, .os_tag = .windows });
const exe = b.addExecutable(.{ .name = "tour", .root_module = b.createModule(.{
    .root_source_file = b.path("src/main.zig"), .target = windows, .optimize = .ReleaseSafe,
}) });
b.installArtifact(exe);
```

::: quiz You run zig build on Linux. What's in zig-out/bin?
- [ ] An error: Windows programs can only be built on Windows
- [ ] tour, a Linux program
- [x] tour.exe (and tour.pdb, its debug information), a Windows program
- [ ] tour.exe, and it runs on Linux

Zig cross-compiles to any target it knows from any computer. Running the result needs Windows.
:::

## Fix it

`build.zig.zon` lost its dependencies, `build.zig` didn't:

```zig
const bars = b.dependency("bars", .{ .target = target, .optimize = optimize }).module("bars");
```

```text
panic: no dependency named bars
```

::: quiz What's wrong?
- [ ] packages/bars has no build.zig
- [x] build.zig.zon must list bars under .dependencies (here .bars = .{ .path = "packages/bars" }) for b.dependency to find it
- [ ] The dependency needs a .hash
- [ ] bars must be added to .paths

`build.zig.zon` says what a package uses; `build.zig` says how. Both name it.
:::

## Build it

### Exercise

A `zig build dist` step: everything `release` does, plus a copy of the `courses` folder and `help.txt` next to each
system's program (`zig-out/release/<system>/courses/...`), so each folder is ready to zip and hand over. Look at
`b.addInstallDirectory` and `b.addInstallFile`. Check by hand that each folder has its program and its courses, and
that the tests still pass.

```sh
zig build dist && ls -R zig-out/release
zig build test --summary all
```

## Stretch

Make the rules a package of their own: move `src/sim` into `packages/sim` with its own `build.zig` and
`build.zig.zon` (and its own fingerprint), offering a `sim` module; the game and `stats` depend on it by path. The
generated built-in courses stay with the game. `zig build test` still runs every test.
