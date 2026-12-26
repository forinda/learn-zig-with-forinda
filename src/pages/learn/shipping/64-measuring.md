---
title: "Measuring"
description: "Check your understanding of build modes, honest benchmarks, the optimiser removing unused work, and reading a profile."
group: "Shipping"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 64-measuring
competency: "I can measure a program and speed it up where it matters"
---

# Measuring

**Read first:** [Measuring](/guide/shipping/64-measuring) in the Guide. This lesson checks you understood it.

## Recall

::: quiz What does ReleaseSafe keep that ReleaseFast takes out?
- [ ] Optimisation
- [x] The safety checks: index out of range, integer overflow and unreachable still panic with a message
- [ ] The standard library
- [ ] Nothing: they're the same

ReleaseFast assumes those mistakes never happen. If one does, the program carries on with a wrong value.
:::

::: quiz Why does the benchmark report the median of nine runs, not the mean?
- [ ] The median is always smaller
- [x] One run slowed by something else on the machine moves the mean, but not the middle value
- [ ] The mean can't be computed for integers
- [ ] Nine is too few for a mean

Warm-up runs come first, uncounted, for the same reason: the first runs pay costs that later ones don't.
:::

::: quiz The profile of a ReleaseFast build says 99.42% of the time is in main. Why?
- [ ] The program has only one function
- [ ] perf can't read ReleaseFast programs
- [x] The optimiser inlined the functions into main; sorting by source line (--sort srcline) shows where inside it
- [ ] main is slow

Inlined code still has debug info saying which line it came from.
:::

## Predict

The timed loop, with the seed a plain `0` and the answer thrown away:

```zig
for (&times_ns) |*time_ns| {
    const start = std.Io.Timestamp.now(io, .awake);
    _ = work(0);
    time_ns.* = @intCast(start.untilNow(io, .awake).toNanoseconds());
}
```

::: quiz In ReleaseFast, roughly what time per race does it report?
- [ ] About 90 µs, like the real benchmark
- [ ] About 2500 µs
- [x] About 0 µs: the answer is unused, so the optimiser removes the work, and the loop times nothing
- [ ] It doesn't compile

The same happens when the answer is used but the input never changes: the compiler works it out once.
:::

## Fix it

A test for the median, with the array declared `const`:

```zig
const times = [_]u64{ 9, 1, 5, 7, 3 };
try std.testing.expectEqual(@as(u64, 5), median(&times));
```

```text
src/bench.zig:62:53: error: expected type '[]u64', found '*const [5]u64'
src/bench.zig:62:53: note: cast discards const qualifier
```

::: quiz What's wrong, and the fix?
- [ ] median should take a `[5]u64`
- [x] median sorts the times in place, so it needs a slice it can change; a `const` array can't be changed, so make it `var`
- [ ] `&times` should be `times`
- [ ] u64 should be usize

A function that takes `[]T` (not `[]const T`) is saying it may change the items.
:::

## Build it

### Exercise

Benchmark `Race.step` on its own: build one race (as `simulate` does), time 1000 calls of `step`, and report the median
nanoseconds per step over nine runs. Make sure the work can't be removed: what does `step` return, and what do you
hand to `doNotOptimizeAway`? Compare Debug and ReleaseSafe. Test first: your work function gives the same answer
twice.

```sh
zig build test --summary all
```
