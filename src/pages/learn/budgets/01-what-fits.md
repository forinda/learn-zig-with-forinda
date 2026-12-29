---
title: "What fits"
description: "Check your understanding of reading constraints as a budget, the sizes at which each growth rate runs out, and why the arithmetic survives being crude."
group: "Problems and budgets"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 01-what-fits
competency: "I can read a problem’s constraints and say which complexities will fit"
---

# What fits

**Read first:** [What fits](/contests/budgets/01-what-fits) in Contests. This lesson checks you understood it.

## Recall

::: quiz A problem says `n ≤ 100000` with a 1-second limit. Which of these is worth writing?
- [ ] An $O(n^2)$ solution: 100,000 is not that large
- [x] An $O(n \log n)$ solution
- [ ] An $O(2^n)$ solution over the subsets
- [ ] An $O(n^3)$ solution, if the constant factor is small

$O(n^2)$ here is $10^{10}$ operations, about a hundred times a one-second budget. $O(n \log n)$ is about 1.7
million, which is nothing.
:::

::: quiz A problem says `n ≤ 22`. What is that constraint hinting at?
- [ ] That the input is too small to matter
- [x] That a solution looking at all $2^n$ subsets is expected
- [ ] That the answer is a simple formula
- [ ] That an $O(n^3)$ solution will be too slow

$2^{22}$ is about 4 million. A tiny `n` with no other structure is usually asking you to enumerate.
:::

::: quiz Why is it fine for the budget arithmetic to ignore constant factors?
- [ ] Constant factors are always close to 1
- [ ] Modern compilers remove them
- [x] The gaps it decides between are large enough that being wrong by a factor of two changes nothing
- [ ] It isn't fine, but there is no alternative

When $O(n^2)$ misses by 200×, a 2× error in the estimate does not move the answer. The arithmetic only fails when a
candidate lands near the line.
:::

::: quiz The same program measured 530 million operations a second in a debug build and 1.42 billion with
`-Doptimize=ReleaseFast`. Which number should you plan against?
- [ ] The debug number: it is the safer estimate
- [x] The optimised one, because that is how the judge builds it
- [ ] Their average
- [ ] Neither: the quoted 100 million is what matters

The judge compiles with optimisations. Timing a debug build is how people conclude a correct solution is too slow.
:::

## Predict

::: quiz `steps(.n_cubed, 10_000_000)` has to be worked out as $10^{21}$, which a `u64` cannot hold. What does this
version return?

```zig
fn mul(a: u64, b: u64) u64 {
    return std.math.mul(u64, a, b) catch std.math.maxInt(u64);
}
```

- [x] The largest `u64`, so the growth rate is reported as not fitting
- [ ] Zero
- [ ] A small wrapped-around number
- [ ] It panics with an integer overflow

`std.math.mul` returns an error instead of wrapping, and `catch` turns that into the maximum. Saturating is the
honest answer here: "more than we can count" and "does not fit" agree.
:::

## Fix it

::: quiz This version of `mul` compiles and passes a test for `steps(.n_squared, 1000)`. What breaks?

```zig
fn mul(a: u64, b: u64) u64 {
    return a *% b;
}
```

- [ ] Nothing: `*%` is the same as `*` for values this small
- [x] It wraps on large inputs, so an impossible algorithm is reported as fitting
- [ ] It makes every result too large
- [ ] It fails to compile for `u64`

`*%` wraps deliberately. $(10^7)^3$ wraps to a small number, `fits` then returns true, and the budget check
recommends an algorithm that would run for longer than you will be alive. The test with small inputs cannot see it,
which is why the step has a test with large ones.
:::

## Build it

Build the step and check the numbers against your own machine.

```text
$ cd code/projects/contests/steps/01-what-fits
$ zig build test
$ zig build run
$ zig build run -Doptimize=ReleaseFast
```

The tests cover the step counts, the saturating multiplication, and the empty input. The two runs give you your
machine's figure in both build modes — write them down, because the rest of this stage refers back to them.

### Exercise

Add $O(n^4)$ to `Growth`, work out by hand the input size at which it runs out against a budget of $10^8$, then add a
test asserting `fits` agrees with you on both sides of that boundary.

Then answer this from the table you printed: at `n = 1000`, is there any growth rate in the enum that fits in one
second but not in one millisecond? Change the budget to find out rather than reasoning about it.
