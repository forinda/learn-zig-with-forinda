---
title: "The hidden constant"
description: "Check your understanding of where binary search loses to a linear scan, why cache behaviour and branch prediction move the crossover, and what growth rates do and do not decide."
group: "Problems and budgets"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 05-the-hidden-constant
competency: "I can tell when a worse complexity still wins at the sizes in front of me"
---

# The hidden constant

**Read first:** [The hidden constant](/contests/budgets/05-the-hidden-constant) in Contests. This lesson checks you
understood it.

## Recall

::: quiz At `n = 64`, binary search makes about a tenth of the comparisons and still took 1.4× as long. Why?
- [ ] The comparison count was wrong
- [x] A linear scan reads memory in order, which the processor prefetches, and its branch predicts correctly
- [ ] Binary search has a more expensive comparison
- [ ] 64 elements do not fit in cache

Counting comparisons assumes every memory read costs the same. They differ by a factor of a hundred or more.
:::

::: quiz Why is binary search's `xs[mid] < want` branch mispredicted about half the time?
- [ ] Because the data is random
- [x] Because halving the range is exactly what makes each outcome a coin flip
- [ ] Because the comparison is on signed integers
- [ ] It is not; the branch is well predicted

It is built into the algorithm. A branch that carried information the predictor could use would mean the search was
not halving.
:::

::: quiz From `n = 1024` upward, binary search's measured time kept rising even though each doubling adds only one comparison. What is that?
- [ ] Measurement noise
- [x] Cache misses: the array outgrows each level of cache and the jumps land further apart
- [ ] The queries got larger
- [ ] Integer division getting slower

The comparison count barely moves. The cost per comparison is what is growing.
:::

::: quiz What is the right conclusion from the table?
- [ ] Prefer linear scans; binary search's advantage is theoretical
- [ ] Prefer binary search; it wins at every size that matters
- [x] Growth rates rule out whole approaches; measurement decides between ones that both fit
- [ ] Always measure before writing any code

By 65,536 binary search is 197× faster, exactly as promised. Both halves of the lesson are true at different sizes.
:::

## Predict

::: quiz The same two searches are run, but the array holds a struct of 64 bytes instead of an `i32`, so eight times fewer elements fit in a cache line. What happens to the crossover at `n = 256`?

- [x] It moves lower: the linear scan loses most of its prefetching advantage, so binary search wins sooner
- [ ] It moves higher: larger elements make binary search's jumps more expensive
- [ ] It does not move: the comparison counts are unchanged
- [ ] Both become too slow to compare

The linear scan's advantage came from reading many useful values per cache line. Fewer per line, less advantage.
:::

## Fix it

::: quiz This binary search passes every test on small slices and fails on very large ones. Where?

```zig
const mid = (low + high) / 2;
```

- [ ] It picks the wrong element when the length is even
- [ ] It loops forever when `low + 1 == high`
- [x] `low + high` overflows once the indices are large enough, and the mid-point lands outside the range
- [ ] It reads `xs[high]`, which is one past the end

The fix is `low + (high - low) / 2`, which can never exceed `high`. This bug sat in widely-used libraries for years,
because no test anyone wrote used a slice large enough.
:::

## Build it

```text
$ cd code/projects/contests/steps/05-the-hidden-constant
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

Your crossover will not be 256 — that number is this machine's cache, and yours differs. What should hold is the
shape: linear wins at the small end, binary wins at the large end, and the crossover is in the hundreds rather than
in single digits.

### Exercise

Run it in a debug build as well as `ReleaseFast` and compare the crossovers. Predict which direction it moves before
you look, and write down why.

Then change `queries` so every query is a value that **is** present, rather than half of them missing. The linear
scan now stops early, on average halfway. Work out what that should do to the crossover, then measure it.

## Stretch

Stage 1 is about knowing what your program costs. These three take that further, and each one ends in a number you
can check.

- **Find your cache sizes by measurement.** Time a linear pass over slices from 1 KB to 64 MB, plotting nanoseconds
  per element. The steps in that curve are the boundaries between your cache levels. Compare what you measure
  against what `lscpu` reports — if they disagree, trust the measurement and work out why.
- **Build the hybrid.** Write a search that scans linearly below your measured crossover and halves above it, then
  stress test it against the plain binary search using the habit from
  [your own cases](/contests/budgets/04-your-own-cases). Measure whether the hybrid actually beats both across the
  whole range, or only looks like it should.
- **Take the arithmetic apart.** The budget page assumed one number for operations a second. Measure three
  separately: adding integers in registers, reading memory in order, and reading memory at random. Report the three
  figures and the ratios between them. Those ratios are the constant factors every page in this stage was waving at,
  and once you have your own you will read the next nine stages differently.
