---
title: "Union by size"
description: "One comparison that bounds every walk by log2 n, the proof in a sentence, and the surprise that the previous step's worst join order becomes this one's best."
group: "Disjoint sets"
order: 2
step: 08-union-by-size
level: "standard"
---

# Union by size

The last step's structure was correct and could cost a full walk of the input. The fix is one comparison in `join`,
and it is enough on its own — no path rewriting, no second idea.

## Hang the smaller under the larger

<<< @/code/projects/contests/steps/08-union-by-size/src/sets.zig#join

Each root now knows how many items its group holds. When two groups merge, the smaller root goes underneath.

## Why that bounds everything

The argument is one sentence, and it is worth reading twice because it is the only proof on this page.

An item only gets **deeper** when its own group is the smaller of the two. When that happens, the group it lands in
is at least twice the size its group was. A group can double at most $\log_2 n$ times before it contains everything.
So nothing can ever be more than $\log_2 n$ hops from its root.

Note what the argument does not depend on: the order the joins arrive in. That is the property the last step
lacked.

## The surprise

Here is the join order that cost the previous step 124 ms for a thousand finds, run against this structure:

```text
$ zig build run -Doptimize=ReleaseFast
built in fast, 100000 items, log2(n) = 16.6

joined in order:      deepest 1 hops, 1000 finds 0.0008 ms
joined in pairs:      deepest 16 hops, 1000 finds 0.0063 ms
```

**Depth 1.** Not 16 — one. The previous step's worst case has become this step's best case, and it is obvious once
seen: joining `i` to `i+1` in order always puts a group of one item under a group of `i`, so the single item hangs
off the big root and nothing else moves.

So the chain order no longer costs anything, and finding the order that *does* cost takes some thought. It is equal
against equal: merge pairs, then merge the pairs into fours, then fours into eights — a knockout tournament. The
swap only leaves a tree deeper when the two groups were the same size, so that is the order that makes it happen
every time.

<<< @/code/projects/contests/steps/08-union-by-size/src/main.zig#order

That order reaches **exactly 16** hops at 100,000 items, and $\log_2 100000 = 16.6$. The bound is not loose.

## What the whole structure looks like

Counting how many items sit at each depth, under the worst order:

<<< @/code/projects/contests/steps/08-union-by-size/src/main.zig#depths

```text
 depth     items
     0         1
     1        17
     2       136
     3       676
     4      2380
     5      6188
     6     11331
     7     16868
     8     19686
     9     18105
    10     13102
    11      7391
    12      3187
    13      1015
    14       225
    15        31
    16         2
```

Those are binomial coefficients. The first few measured counts are 1, 17, 136, 676, against
$\binom{17}{0}, \binom{17}{1}, \binom{17}{2}, \binom{17}{3} = 1, 17, 136, 680$ — the shortfall at the fourth is
because 100,000 is not a power of two, so the last tournament round is incomplete and $2^{17}$ would be 131,072.

The reason is worth seeing: in a knockout tournament an item's depth is the number of rounds its group *lost*, and
counting how many ways to lose $k$ of 17 rounds is exactly what a binomial coefficient does.

**Two items out of 100,000 are at the full depth of 16.** The average is far better than the bound, which is the
first hint of what the next two steps make precise.

## In the project

A test asserts the bound holds under 200 random join orders, not just the tournament — the bound is a property of
the rule, not of a particular order. A second test asserts the tournament reaches exactly $\log_2 n$ at a power of
two, so a regression that weakened the rule would be caught by a number rather than by an inequality that still
happened to hold.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/08-union-by-size/src/sets.zig [sets.zig]
<<< @/code/projects/contests/steps/08-union-by-size/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/disjoint-sets/02-union-by-size) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
