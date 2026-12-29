---
title: "Almost constant"
description: "Measuring the amortised cost across 4096-fold growth in n: the cost per walk moves from 0.565 to 0.563 while log2 n doubles, and what that measurement is and is not."
group: "Disjoint sets"
order: 4
step: 10-almost-constant
level: "hard"
---

# Almost constant

The claim usually made about union-find is that each operation costs $O(\alpha(n))$, where $\alpha$ is the inverse
Ackermann function, which is less than 5 for any $n$ that fits in this universe. The claim is true. Its proof is
long, subtle, and not something you reconstruct at a contest.

This page does the thing that is actually useful: it measures.

## What to measure

Not a worst case built to order. A run of the kind a problem actually asks — mostly questions, some joins, in no
helpful order:

<<< @/code/projects/contests/steps/10-almost-constant/src/main.zig#mixed

Three operations in four are questions. Hops are counted **before** any rewriting, so the number is what the
structure really paid rather than what it was left looking like afterwards.

## The table

```text
$ zig build run -Doptimize=ReleaseFast
Four operations per item, three of them questions. Hops counted before any rewriting.

         n   log2(n)     total hops   hops per walk
      1024        10           3473           0.565
      4096        12          13755           0.560
     16384        14          55367           0.563
     65536        16         220974           0.562
    262144        18         885981           0.563
   1048576        20        3539208           0.563
   4194304        22       14162594           0.563
```

`n` grows **4096-fold** down that table. $\log_2 n$ goes from 10 to 22. The cost per walk goes from 0.565 to 0.563 —
it does not grow at all, and if anything it drifts very slightly down.

Had the cost been logarithmic, the last row would be 2.2 times the first. Had it been constant with a bad constant,
the figure would be flat but large. It is flat and small.

## Why under one hop

0.563 hops per walk is less than one, which looks impossible until you see what is being counted. Most walks are
over before they start: the item asked about is already a root, or already points straight at one, so the walk costs
zero or one hop. Averaged over three questions per item, with compression flattening everything touched, the mean
lands below 1.

This is also why the amortised claim is about *sequences* rather than operations. A single `find` on a fresh
structure can cost $\log_2 n$ hops. What cannot happen is many of them in a row.

## What this measurement is not

Worth being exact about, because it would be easy to overclaim from a table this clean.

**It is not the proof.** The table shows the cost is flat across these sizes with these operation mixes. It cannot
rule out some adversarial sequence that behaves differently, and the $\alpha(n)$ result is what does that. Tarjan's
1975 analysis is the source, and it is worth knowing it exists even if you never work through it.

**It is not a worst case.** The operations are random. A setter choosing the sequence deliberately would do worse —
though the theorem says not much worse, which is the entire point of the theorem.

**It does not say $\alpha(n)$ is 0.563.** The measured figure is hops in one implementation on one machine with one
mix of operations. What transfers is the shape — flat in `n` — not the number.

## What to do with it

Treat union-find as constant per operation when budgeting, the way
[what fits](/contests/budgets/01-what-fits) treats an array index as constant. A solution doing $m$ disjoint-set
operations costs about $m$. That is why [Kruskal](/contests/disjoint-sets/05-kruskal) is dominated entirely by its
sort, and why the structure almost never appears in a complexity analysis as anything but a constant factor.

## In the project

The test pins the claim in the form it is actually used:

```zig
// log2 doubled from 10 to 20. If the cost were logarithmic, the ratio would be near 2.
try std.testing.expect(per_walk[1] / per_walk[0] < 1.5);
```

The project's files:

::: code-group
<<< @/code/projects/contests/steps/10-almost-constant/src/sets.zig [sets.zig]
<<< @/code/projects/contests/steps/10-almost-constant/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/disjoint-sets/04-almost-constant) Quizzes on what you just read, a snippet
to predict, a bug to fix, and this step to build yourself.
:::
