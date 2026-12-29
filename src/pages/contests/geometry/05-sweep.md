---
title: "Moving a line across the plane"
description: "The closest pair in O(n log n), and the counting argument the whole algorithm rests on — measured. A box d by 2d holds at most 6 points, and in practice it holds one."
group: "Geometry"
order: 5
step: 53-sweep
level: "hard"
---

# Moving a line across the plane

Sort the events, move a line across the plane, and keep only what the line currently touches. This is the last
idea in the stage and the most general.

The closest pair of points is the clearest example. The obvious algorithm tries every pair; the sweep's whole
contribution is **an argument about how few points can be near the line at once**.

## The sweep

<<< @/code/projects/contests/steps/53-sweep/src/sweep.zig#closest

`active` holds the points whose $x$ is within the current best distance of the sweep line, kept sorted by $y$.
For each new point, only the active points within the best distance in $y$ can possibly be closer.

```text
the closest pair of random points
        points            sweep      every pair      closest (squared)
          2000           0.23 ms           3.1 ms           360746224009   same: yes
          8000           1.33 ms          34.2 ms             4227830946   same: yes
         32000           3.40 ms         465.0 ms             1359142045   same: yes
        128000          13.98 ms         too slow               38135169
```

## The argument, measured

Every active point is at least $d$ from every other, where $d$ is the best distance so far, and they all lie in a
strip of width $d$ and height $2d$. A box $d$ by $2d$ holds at most **6** points pairwise $d$ apart, so each new
point compares against at most 6 — a constant, which is why the sweep is $O(n \log n)$ rather than $O(n^2)$.

That bound is the algorithm. So it is worth counting.

```text
how many points a new point actually compares against
        points   worst for any one point   average
          1000                         2      0.01
         10000                         2      0.00
        100000                         1      0.00
       1000000                         2      0.00
```

Measured, the numbers are far **below** the bound: the worst any single point sees is one or two, and the average
rounds to zero. On random points the best distance collapses within the first few hundred points, after which
the strip is so thin that it is usually empty.

The bound of 6 is what makes the algorithm provably linear per point. It is not what the algorithm does.

## A bug the test caught

The $y$ window needs the square root of the best squared distance, and taking a real square root would reintroduce
the rounding this stage avoids. So it uses an integer ceiling — and a ceiling rounds **up**.

That means the lowest point in the window can have $dy^2$ strictly greater than `best` while still being worth
checking. The original scan broke out of the loop on that first element and found nothing. Duplicate points came
back as 1 apart instead of 0, and the cross-test against every pair is what said so.

The fix is one clause: break only when `dy > 0 and dy * dy > best`. The comment in the code names the bug, since
the line looks redundant without it.

## Any two crossing

<<< @/code/projects/contests/steps/53-sweep/src/sweep.zig#anycross

```text
do any two of these axis-aligned segments touch?
      segments            sweep      every pair   agree
          1000           0.09 ms           4.0 ms   yes
          4000           0.37 ms          62.5 ms   yes
         16000           1.68 ms         998.8 ms   yes
```

Restricted to axis-aligned segments on purpose. The general Bentley–Ottmann sweep needs a comparator whose order
**changes as the line moves**, which is a real data-structure problem rather than a geometry one; the
axis-aligned case keeps the sweep idea and drops that difficulty, and it is the version contests ask for.

The event order matters: opens before verticals before closes at the same $x$, so a vertical touching the very
end of a horizontal still counts. Getting that order wrong misses exactly the touching cases — the same lesson as
[step 51](/contests/geometry/03-intersection), arriving as a sort comparator instead of an `if`.

"Do any two cross" and "how many pairs cross" are different questions, and only the first has a sweep answer: the
second has up to $n^2$ pairs to report, and no algorithm beats that when they all cross. **Noticing which one a
problem asks is worth more than either algorithm.**

## In the project

The closest-pair cross-test uses coordinates in a range of 40 with up to 120 points, so there are many ties and
near-ties — which is where a sweep goes wrong, and where the ceiling bug was found. A wide coordinate range would
have passed.

There is also a test that instruments the sweep and asserts the comparison count stays under 40 — not 6, because
early in the sweep the best distance is still large. Asserting the textbook constant would have been a test that
fails for a correct implementation.

The segment sweep's cross-test asserts only the sound direction, with a comment saying why: the sweep compares
verticals against horizontals, so two overlapping parallel segments are a crossing it does not look for.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/53-sweep/src/sweep.zig [sweep.zig]
<<< @/code/projects/contests/steps/53-sweep/src/main.zig [main.zig]
:::

Stage 9 ends here. [Practice: geometry](/contests/geometry/practice) has six more problems, including Pick's
theorem — which counts the integer points inside a polygon of area $10^{18}$ without looking at any of them.

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/geometry/05-sweep) Quizzes on what you just read, a snippet to predict, a
bug to fix, and this step to build yourself.
:::
