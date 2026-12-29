---
title: "The rubber band"
description: "Andrew's monotone chain, and the single comparison that decides what a hull even is. Four million points give a hull of 36 vertices, and 86% of the time is the sort."
group: "Geometry"
order: 4
step: 52-hull
level: "standard"
---

# The rubber band

The convex hull is the smallest convex shape containing every point. Picture a rubber band snapped around a set
of pins: the hull is which pins it touches, in order.

```text
the hull of 10 points: 4 vertices
  . . # . . . . . . . . . .
  . . . . . . . . # . . . .
  . . . . . . . o . . . . .
  . . . . o . . . . . . . .
  . . . . . . . . . . . . .
  . . . . . . . . . . . . .
  . . . o . . . . . . . . .
  . . . . . . o . . . . . .
  . . . . . . . . . . . . #
  # . . . . . o . . . . . .
  # on the hull, o inside it
  the hull encloses an area of 80
```

## Monotone chain

<<< @/code/projects/contests/steps/52-hull/src/hull.zig#chain

Sort by coordinate, then sweep left to right building the lower boundary and right to left building the upper
one. Each sweep keeps a stack and pops whenever the last three points turn the wrong way — one cross product,
again.

## The one line that decides what a hull is

```text
four points along the bottom edge of a square
  hull vertices with <= 0 (collinear excluded):   4
  hull vertices with <  0 (collinear kept):       6
```

Both are **right answers to different questions**: "the vertices of the hull" against "every input point on its
boundary". A problem means one of them, and this single comparison is what decides which.

It is also where most wrong hulls come from, because either choice passes any test whose points are in general
position — which random points nearly always are. The project has a test with four points along one edge for
exactly this reason, and it asserts both counts rather than one.

## What a hull costs

```text
hulls of random points in a square
        points   hull vertices       time   of which sorting   expected ~ c*log(n)
         10000              26         1 ms                76%                    25
        100000              36        10 ms                78%                    31
       1000000              42       131 ms                83%                    37
       4000000              36       614 ms                86%                    41
```

Two things worth reading here.

The hull of $n$ random points in a square has about $O(\log n)$ vertices, so **four million points give a hull of
36**. The prediction column tracks the measurement across three orders of magnitude.

And 76–86% of the time is the sort, measured rather than assumed. The sweep is linear and the sort is not, so a
problem whose points arrive sorted is a genuinely different problem — and if you are going to optimise anything
here, it is not the sweep.

## The farthest pair

<<< @/code/projects/contests/steps/52-hull/src/hull.zig#diameter

The farthest pair is always two hull vertices, so the hull does most of the work and rotating calipers walk it
once.

```text
the farthest pair of points
        points   rotating calipers      every pair
          2000              0.17 ms          2.0 ms   same: yes
          8000              0.72 ms         31.8 ms   same: yes
         32000              3.14 ms        515.1 ms   same: yes
```

Squared distances throughout, so no square root and nothing approximate — the comparison driving the calipers is
a cross product.

## In the project

Three separate claims, checked separately, because they fail in different ways:

1. No input point is outside the hull.
2. Every hull vertex is a real input point. **A hull that invents a vertex satisfies claim 1 perfectly**, so this
   is not a formality.
3. No three consecutive hull vertices are collinear, which is what excluding them means.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/52-hull/src/hull.zig [hull.zig]
<<< @/code/projects/contests/steps/52-hull/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/geometry/04-hull) Quizzes on what you just read, a snippet to predict, a
bug to fix, and this step to build yourself.
:::
