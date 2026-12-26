---
title: "Shipping it"
description: "Check your understanding of versions, the mode to ship, stripping, cross-compiled releases, a release workflow, and handing a project over."
group: "Shipping"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 67-shipping
competency: "I can ship a program for every system"
---

# Shipping it

**Read first:** [Shipping it](/guide/shipping/67-shipping-it) in the Guide. This lesson checks you understood it.

## Recall

::: quiz Why ship the game in ReleaseSafe?
- [ ] It's the smallest
- [x] It keeps the safety checks, and after step 65 it's nearly as fast as ReleaseFast: a bug shows as a panic that names it, not a quietly wrong race or a broken save
- [ ] ReleaseFast can't be cross-compiled
- [ ] Debug info is required for releases

A wrong answer nobody notices is worse than a crash.
:::

::: quiz What does strip take out, and what does it cost?
- [ ] The safety checks; the program gets faster
- [x] The debug info (addresses to files and lines); a panic then prints addresses, not file names and lines
- [ ] Unused functions; nothing
- [ ] The C library; the program needs one installed

On Linux it took the game from 11.9 MB to 2.3 MB.
:::

::: quiz Why does the release workflow check the tag against build.zig.zon?
- [ ] GitHub requires it
- [x] The two are written in different places and can drift; publishing v0.2.0 of a program that says 0.1.0 would confuse everyone, so the job stops first
- [ ] To choose which systems to build
- [ ] To sign the program

A check that runs every time beats a step someone has to remember.
:::

## Predict

`build.zig.zon` changed to `.version = "0.2.0"`, then:

```sh
zig build release
ls zig-out/release
```

::: quiz What folders are there?
- [ ] aarch64-macos x86_64-linux x86_64-windows
- [x] tour-0.2.0-aarch64-macos tour-0.2.0-x86_64-linux tour-0.2.0-x86_64-windows
- [ ] tour-0.1.0-aarch64-macos tour-0.1.0-x86_64-linux tour-0.1.0-x86_64-windows
- [ ] One folder, tour-0.2.0

The version is read from the zon each build, for the folder names and for --version.
:::

## Fix it

`build.zig` without the line that adds the version to the build options:

```text
src/main.zig:85:52: error: root source file struct 'options' has no member named 'version'
```

::: quiz What's wrong?
- [ ] main.zig must import build.zig.zon itself
- [x] build_options only has what build.zig adds with addOption; add `options.addOption([]const u8, "version", version)`
- [ ] The version must be a number
- [ ] --version must be the first argument

The build options module is generated from what build.zig says, nothing more.
:::

## Build it

### Exercise

Put the game's one-line description in `build.zig.zon` too (`.description = "A cycling race in your terminal."`: the
zon accepts it, and `@import("build.zig.zon").description` reads it), pass it in as a build option, and make `--help`
start with it. Test first: the help's first line is the description.

```sh
zig build test --summary all
```

## Stretch

The spec's optional bonus: a second renderer with raylib, keeping the terminal one. The race, rules and saves don't
change; only the drawing does. Outline it before writing any code: which module the renderer lives behind (what
`screen.zig`, `road.zig` and the HUD do now, as one interface), what `zig fetch` adds to `build.zig.zon`, and how
`zig build run -Drenderer=raylib` picks one. Then build the smallest version: the road and the riders as rectangles.
