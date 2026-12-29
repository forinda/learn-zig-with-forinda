---
title: "The rubber band"
description: "Check your understanding of the collinear comparison, why four million points give a hull of 36, and why 'every hull vertex is a real point' needs its own test."
group: "Geometry"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 52-hull
competency: "I can build the convex hull of a set of points"
---

# The rubber band

**Read first:** [The rubber band](/contests/geometry/04-hull) in Contests. This lesson checks you understood it.

## Recall

::: quiz What does changing `<= 0` to `< 0` in the pop condition do?
- [ ] It breaks the hull
- [x] It keeps input points lying exactly on an edge — both are right answers, to "the vertices of the hull" and
  "every input point on its boundary"
- [ ] It reverses the winding
- [ ] It makes the hull concave

And either choice passes any test whose points are in general position, which is where most wrong hulls come
from.
:::

::: quiz Four million random points in a square gave a hull of 36 vertices. Why so few?
- [ ] Because most points were duplicates
- [x] Because the hull of $n$ random points in a square has about $O(\log n)$ vertices
- [ ] Because collinear points were excluded
- [ ] Because of the sort order

The prediction column tracked the measurement across three orders of magnitude.
:::

::: quiz 76–86% of the build time was the sort. What follows?
- [ ] That the sweep should be optimised
- [x] That a problem whose points arrive sorted is a genuinely different problem — and the sweep is not where any
  optimisation belongs
- [ ] That the sort is implemented badly
- [ ] That the hull is too small to matter

Measured per size rather than assumed, which is why the share is a column.
:::

::: quiz Why does "every hull vertex is a real input point" need its own test?
- [ ] It is implied by the other checks
- [x] Because a hull that invents a vertex satisfies "no point is outside the hull" perfectly — the two claims
  fail in different ways
- [ ] To check the sort
- [ ] Because of duplicate points

Three claims, checked separately.
:::

## Predict

::: quiz What does `build` return for four points along a single line?

- [x] 2 — the two extreme points, since every point between them lies on the edge joining them and is popped
- [ ] 4, since no point is inside
- [ ] 1
- [ ] It fails, since a hull needs three points

The doubled area of the result is zero, which the project asserts. A degenerate hull is a real output, not an
error case.
:::

## Fix it

::: quiz This monotone chain builds the upper hull wrongly. What is missing?

```zig
var i = n - 1;
while (i > 0) : (i -= 1) {
    const p = points[i - 1];
    while (k >= 2 and g.cross(hull[k - 2], hull[k - 1], p) <= 0) k -= 1;
    hull[k] = p;
    k += 1;
}
```

- [ ] The loop direction
- [x] The lower bound `k >= lower` instead of `k >= 2` — without it the upper chain can pop points belonging to
  the lower chain and destroy it
- [ ] `points[i - 1]` should be `points[i]`
- [ ] The `<= 0` should be `< 0`

The lower chain's last point is deliberately left in place as the upper chain's first, and `lower = k + 1` is
what protects everything before it. With `k >= 2` the bug appears only when the upper chain pops back far
enough — so small point sets look fine.
:::

## Build it

```text
$ cd code/projects/contests/steps/52-hull
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

Three separate claims are checked over 1,500 random point sets, and the diameter against every pair.

### Exercise

Measure the hull size for points drawn from a **disc** rather than a square, and compare with the square. The
theory says $O(n^{1/3})$ for a disc against $O(\log n)$ for a square — far more vertices, not fewer. Predict
which is bigger at $n = 10^6$ before you measure, then check.

Then implement the other collinear policy as a flag rather than an edited comparison, and write the test that
pins down both behaviours on the same input. That test is the thing worth keeping: it is the one that tells a
future reader which question the function answers.
