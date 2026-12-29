---
title: "What fits"
description: "Reading a problem's constraints as a budget, the arithmetic that rules out most algorithms before you write any code, and measuring what your own machine actually does in a second."
group: "Problems and budgets"
order: 1
step: 01-what-fits
level: "warm-up"
---

# What fits

Every contest problem tells you how big the input gets and how long you have. Most people read those two lines and
move on. They are the most useful lines on the page: together they rule out nearly every algorithm you might have
reached for, before you write anything.

This section, **Contests**, teaches the algorithms competitive programming assumes you already know, built from
nothing and measured rather than asserted. You need [functions](/guide/basics/07-functions),
[structs](/guide/structure/10-structs) and [arrays and slices](/guide/basics/08-arrays-and-slices). Part 5 of the
Guide covers the groundwork this section builds on, and each stage links back where it needs to.

## Two lines and a budget

A problem says: `1 ≤ n ≤ 200000`, time limit 2 seconds. That is a budget. The question is not "is my algorithm
fast?" but "does my algorithm's step count stay inside it at this `n`?"

The arithmetic is deliberately crude. Suppose a machine does 100 million simple operations a second — we will
measure the real figure in a moment. Two seconds is then 200 million operations, and:

- An $O(n)$ pass over 200,000 items is 200,000 operations. It fits about a thousand times over.
- $O(n \log n)$ is 200,000 × 18, about 3.6 million. Comfortable.
- $O(n^2)$ is 200,000 × 200,000 — **40 billion**. Two hundred times the budget. It is not close, and no amount of
  careful coding closes a gap like that.

So the constraints have already told you: whatever you write must be about $O(n \log n)$. You learned that before
choosing a single data structure.

## Why crude is enough

The obvious objection: real operations are not all the same cost, and this ignores constant factors entirely.

Both true. It survives because the decision it feeds is coarse. Look at the gaps — $O(n^2)$ at this size missed by a
factor of 200. Being wrong by two, or even ten, changes nothing about the conclusion. The arithmetic only fails you
when a candidate lands near the line, and then the answer is to measure rather than to argue.

Constant factors are also the thing you cannot know before writing the code. Growth rate you can read off the
algorithm.

## The sizes worth memorising

Against a budget of roughly $10^8$, these are the input sizes at which each growth rate runs out:

| Growth | Fits up to about |
| --- | --- |
| $O(\log n)$ | anything |
| $O(n)$ | 100,000,000 |
| $O(n \log n)$ | 4,000,000 |
| $O(n \sqrt n)$ | 460,000 |
| $O(n^2)$ | 10,000 |
| $O(n^3)$ | 460 |
| $O(2^n)$ | 26 |

Read it backwards and it becomes a hint system. `n ≤ 20` with no obvious structure is often asking for $O(2^n)$ over
every subset. `n ≤ 500` leaves room for $O(n^3)$, which is the shape of several classic algorithms. `n ≤ 200000`
means sorting or something like it.

## Measure the machine

"About 100 million a second" is the figure everyone quotes. It is worth finding out what your own machine does,
because the number moves by more than you would expect.

<<< @/code/projects/contests/steps/01-what-fits/src/main.zig#measure

A warm-up pass runs first so the first timing is not the odd one out, and `doNotOptimizeAway` keeps the compiler
from deleting a loop whose result nobody uses — without it you would be timing nothing at all.

The clock comes from `init.io`. The `awake` clock only ever moves forward, so a measurement cannot come out negative
the way a wall clock's can if something resets it mid-run.

## In the project

The growth rates live in their own file, as an enum and a step count:

<<< @/code/projects/contests/steps/01-what-fits/src/budget.zig#steps

Saturating multiplication matters more than it looks. $2^{64}$ and $(10^7)^3$ both pass what a `u64` holds, and
wrapping would make them come out small — so an algorithm that could not finish this century would be reported as
fitting:

<<< @/code/projects/contests/steps/01-what-fits/src/budget.zig#saturate

The program measures the machine, then prints which growth rates stay inside one second's worth of operations:

```text
$ zig build run
100000000 simple operations took 0.189 s, built in debug
so this machine does about 530487647 of them a second

growth                   20        1000      100000     1000000
log n                  fits        fits        fits        fits
n                      fits        fits        fits        fits
n log n                fits        fits        fits        fits
n sqrt n               fits        fits        fits          no
n^2                    fits        fits          no          no
n^3                    fits          no          no          no
2^n                    fits          no          no          no
```

530 million, not 100 million — this machine is five times the quoted figure. That is the usual direction, and it is
why the quoted figure is safe to plan with: it leaves margin.

Now build it again with optimisations on:

```text
$ zig build run -Doptimize=ReleaseFast
100000000 simple operations took 0.070 s, built in fast
so this machine does about 1422370340 of them a second
```

**2.7 times faster, same source.** The judge compiles with optimisations, so the debug figure is not the one you are
being measured against. It is also the figure you will see if you time your own program without thinking about it,
which is how people conclude their correct solution is too slow.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/01-what-fits/src/budget.zig [budget.zig]
<<< @/code/projects/contests/steps/01-what-fits/src/main.zig [main.zig]
<<< @/code/projects/contests/steps/01-what-fits/build.zig [build.zig]
<<< @/code/projects/contests/steps/01-what-fits/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/budgets/01-what-fits) Quizzes on what you just read, a snippet to predict, a
bug to fix, and this step to build yourself.
:::
