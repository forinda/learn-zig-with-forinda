---
title: "Proving a greedy choice is safe"
description: "The exchange argument does not just verify a greedy algorithm — it tells you what to sort by. The swap is the algebra, and the comparison falls out of it."
group: "Greedy and games"
order: 1
step: 55-exchange
level: "warm-up"
---

# Proving a greedy choice is safe

A greedy algorithm takes the best-looking option and never reconsiders. Whether that is correct is not a matter
of taste, and it is not settled by passing tests — [stage 6](/contests/dynamic-programming/04-intervals)
measured an appealing greedy idea that is wrong on 17.5% of inputs and only 3% off, which is exactly the kind of
wrong that passes tests.

The **exchange argument** settles it. Take any optimal answer. Show that if it disagrees with the greedy choice,
you can swap two of its elements to agree with the greedy choice *without making it worse*. Repeating the swap
turns any optimal answer into the greedy one, so the greedy one is optimal too.

The part worth learning is that **the argument tells you what to sort by**.

## Reading the order off the swap

Each job has a length and a weight, finishes at the sum of the lengths up to and including it, and costs its
weight times that. What order minimises the total?

Take two adjacent jobs `a` then `b`, starting at time $t$. Those two cost

$$w_a(t + l_a) + w_b(t + l_a + l_b)$$

and swapping them gives

$$w_b(t + l_b) + w_a(t + l_b + l_a)$$

Everything else in the schedule is unchanged, because the two together occupy the same span either way.
Subtracting, `a` first is at least as good exactly when

$$l_a w_b \le l_b w_a$$

<<< @/code/projects/contests/steps/55-exchange/src/exchange.zig#schedule

That comparison **is** the sort order. You did not guess an ordering and test it; you wrote down the swap and
read the ordering off it.

```text
four jobs, scheduled three ways
                    order   total weighted completion time
           shortest first   (1,2) (2,1) (3,1) (4,6)   cost 71
           heaviest first   (4,6) (1,2) (3,1) (2,1)   cost 52
         by length/weight   (1,2) (4,6) (2,1) (3,1)   cost 49
```

## Neither plausible ordering is close

```text
the two plausible orderings, over 200000 random sets of 6 jobs
            ordering     worse than optimal   average overspend   worst
      shortest first                95.8%                16.3%   156.4%
      heaviest first                95.7%                16.3%   157.9%
```

Both are wrong on 96% of inputs and by 16% on average. That is the **comfortable** case: you would notice.
Stage 6 measured the dangerous kind — wrong on 17.5% of inputs and only 3% off, which passes your own tests and
fails the judge's.

## The interval version, and what the argument does not say

<<< @/code/projects/contests/steps/55-exchange/src/exchange.zig#intervals

Let an optimal answer's first interval be $x$, and let $g$ be the one ending earliest. Since $g$ ends no later
than $x$, replacing $x$ with $g$ cannot conflict with anything the optimal answer took after $x$. So there is an
optimal answer starting with $g$, and the argument repeats on what is left.

Note what this does **not** say. It does not say the earliest-ending interval is in *every* optimal answer; it
says there is *an* optimal answer containing it. That distinction is the whole content of the technique, and
confusing the two is how people end up believing wrong greedy algorithms.

## What greedy buys

```text
scheduling by the exchange order
          jobs        time                        total cost
        100000         9 ms                   652039101257196
       1000000       124 ms                 65108032034482565
      10000000      1541 ms               6498482994150992982
```

Ten million jobs in a few seconds, because the whole algorithm is one sort. Searching permutations would be
$10000000!$ orderings.

That gap is why it is worth proving a greedy choice correct rather than settling for a table — but the proof has
to come first, because **an unproven greedy algorithm is just a guess that runs quickly**.

## In the project

The schedule is checked against **every permutation** of up to 7 jobs, 2,000 times, by Heap's algorithm. The
intervals are checked against every subset of up to 14, with each subset tested for overlaps.

There is also a test asserting that sorting by length alone and by weight alone are each wrong on *most* inputs.
Asserting that a wrong ordering is often wrong, rather than merely that it can be, is what makes that a useful
test instead of a reassuring one.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/55-exchange/src/exchange.zig [exchange.zig]
<<< @/code/projects/contests/steps/55-exchange/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/greedy-and-games/01-exchange) Quizzes on what you just read, a snippet
to predict, a bug to fix, and this step to build yourself.
:::
