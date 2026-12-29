---
title: "The hidden constant"
description: "Where binary search loses to a linear scan on the same sorted data, why the crossover sits in the hundreds rather than at 2, and what that implies for an algorithm chosen on growth rate alone."
group: "Problems and budgets"
order: 5
step: 05-the-hidden-constant
level: "hard"
---

# The hidden constant

Growth rates compare algorithms as `n` goes to infinity. Contests do not run at infinity. They run at the `n` in the
constraints, and at some of those sizes the worse growth rate wins — not by a little, and not rarely.

This page measures one such case: binary search against a linear scan, on the same sorted array.

## The comparison that should not be close

Searching a sorted slice of 64 values: a linear scan makes up to 64 comparisons, binary search at most 6. By the
only measure we have used so far, binary search should win by about ten times.

<<< @/code/projects/contests/steps/05-the-hidden-constant/src/search.zig#linear

<<< @/code/projects/contests/steps/05-the-hidden-constant/src/search.zig#binary

```text
$ zig build run -Doptimize=ReleaseFast
1024 queries per timing, best of 7

       n     linear     binary   winner
       4      5.2us     10.4us   linear
      16      8.9us     17.8us   linear
      64     17.7us     24.9us   linear
     256     52.2us     32.2us   binary
    1024    203.3us     41.1us   binary
    4096    787.7us     50.8us   binary
   16384   3087.8us     59.8us   binary
   65536  14774.3us     75.0us   binary

Binary search first wins at n = 256.
```

At `n = 64`, where binary search makes a tenth of the comparisons, **it takes 1.4 times as long**. The crossover is
at 256, not at 2.

## Why

Two reasons, and they compound.

**The memory, not the comparisons.** A linear scan reads addresses in order. The processor notices that and fetches
the next cache line before the loop asks for it, so most reads cost nothing to wait for. Binary search jumps to the
middle, then a quarter, then an eighth — each read lands somewhere unrelated to the last, and on a large array
nearly every one of them waits for memory. Counting comparisons implicitly assumes all memory reads cost the same.
They differ by a factor of a hundred or more.

**The branch.** A linear scan's test fails every time until the one time it succeeds, so the processor predicts it
correctly and keeps the pipeline full. Binary search's `xs[mid] < want` is a coin flip by construction — that is
what halving the range means — so it is mispredicted about half the time, and each misprediction throws away work
already started.

Notice what the table shows about the second column: from `n = 1024` upward, binary search's time keeps rising even
though it only adds one comparison per doubling. Those are cache misses, not comparisons.

## What to do with this

Not "binary search is bad". It wins from 256 onwards and by 65,536 it is **197 times faster**, which is what the
growth rates promised. The useful conclusions are narrower:

**Growth rates decide the shape; measurement decides the detail.** The budget arithmetic of
[what fits](/contests/budgets/01-what-fits) is still how you rule out $O(n^2)$ at `n = 200000`. It is not how you
choose between two algorithms that both fit.

**Small inner loops are where this bites.** An outer loop running a million times with a 64-element search inside it
is exactly the shape where the "better" algorithm costs you. Many library sorts do this deliberately: quicksort
until the partition is small, then insertion sort, because below about 16 elements the $O(n^2)$ algorithm wins.

**Memory layout is a constant factor you control.** This is the one worth remembering. The two searches here do the
same comparisons on the same data; the difference is entirely in the order they touch it.

## In the project

Both searches are checked against each other on every value across a generated slice, with half the queries landing
on values that are not present. A fast search that is wrong on the not-found path is a bug that examples rarely
catch, because examples usually search for something that is there.

The mid-point is `low + (high - low) / 2` rather than `(low + high) / 2`. The second overflows once the indices are
large enough — a famous bug that sat in widely-used libraries for years, and one that no small test will find.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/05-the-hidden-constant/src/search.zig [search.zig]
<<< @/code/projects/contests/steps/05-the-hidden-constant/src/main.zig [main.zig]
:::

Stage 1 ends here. [Practice: problems and budgets](/contests/budgets/practice) has six more problems on this
stage's technique, with the tests written and the solutions out of sight until you want them.

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/budgets/05-the-hidden-constant) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
