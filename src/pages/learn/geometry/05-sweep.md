---
title: "Moving a line across the plane"
description: "Check your understanding of the box argument, why the measured comparison count is one rather than six, and the ceiling-square-root bug the cross-test caught."
group: "Geometry"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 53-sweep
competency: "I can avoid floating-point error by staying in integers"
---

# Moving a line across the plane

**Read first:** [Moving a line across the plane](/contests/geometry/05-sweep) in Contests. This lesson checks you
understood it.

## Recall

::: quiz Why can a new point compare against at most 6 active points?
- [ ] Because the active set is capped at 6
- [x] Because every active point is at least $d$ from every other and they all lie in a strip $d$ wide and $2d$
  tall — a box that size holds at most 6 points pairwise $d$ apart
- [ ] Because the points are sorted
- [ ] Because of the binary search

That bound is the algorithm: a constant per point rather than a fraction of $n$.
:::

::: quiz Measured, the worst any point saw was one or two comparisons. Does that contradict the bound of 6?
- [ ] Yes, the bound must be wrong
- [x] No — on random points the best distance collapses within the first few hundred, after which the strip is
  usually empty; the bound is what makes it provably linear, not what it does
- [ ] Yes, the measurement must be wrong
- [ ] They measure different things

Which is why the project's test asserts "under 40" rather than "at most 6".
:::

::: quiz Why does the project's test assert a comparison count under 40 rather than at most 6?
- [ ] To leave room for error
- [x] Because early in the sweep the best distance is still large, so a few points genuinely see more — asserting
  the textbook constant would fail for a correct implementation
- [ ] Because the bound is only average-case
- [ ] Because 6 is wrong

A test that fails on correct code is worse than no test.
:::

::: quiz Why are the segments in `anyCrossing` restricted to axis-aligned?
- [ ] Because the general case is impossible
- [x] Because the general Bentley–Ottmann sweep needs a comparator whose order changes as the line moves — a
  data-structure problem rather than a geometry one, and the axis-aligned case keeps the idea without it
- [ ] Because contests only ask axis-aligned
- [ ] To avoid floating point

It is also the version contests ask for.
:::

## Predict

::: quiz Two identical points are in the input. What should `closestPair` return, and what did the buggy version
return?

- [x] 0; the buggy version returned 1 — the ceiling square root made the window's lowest point fail the
  `dy * dy > best` test, so the scan broke on its first element and never compared them
- [ ] 0 in both cases
- [ ] An error, since distance zero is degenerate
- [ ] The maximum i128

A ceiling that is one too large costs a comparison; the break turned that extra comparison into a skipped one.
:::

## Fix it

::: quiz This is the buggy scan. Which input shows it?

```zig
var j = lowerBoundY(scratch[0..active_len], p.y - isqrtCeil(best));
while (j < active_len) : (j += 1) {
    const dy: i128 = scratch[j].y - p.y;
    if (dy * dy > best) break;
    const d = g.squaredDistance(scratch[j], p);
    if (d < best) best = d;
}
```

- [ ] Points spread over a wide range
- [x] Points packed into a small range, where ties make `best` small and the ceiling overshoots — duplicate points
  come back as 1 apart
- [ ] A single point
- [ ] Points all on one line

The window starts below `p`, so `dy` is negative there and `dy * dy` can exceed `best` on an element still worth
checking. Breaking on the negative side is the bug; the fix tests `dy > 0` as well. A cross-test over a wide
coordinate range would never have found it.
:::

## Build it

```text
$ cd code/projects/contests/steps/53-sweep
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The closest pair is checked against every pair over 3,000 point sets packed into a range of 40, which is what
caught the ceiling bug.

### Exercise

Build the input that actually reaches the bound of 6 comparisons: points arranged so the best distance stays
large while the strip stays full. Report the worst count you can reach, and say what arrangement you used.

Then extend the sweep to report the closest pair *between two sets* — the closest red point to any blue point —
rather than within one. State what changes in the box argument before you write it: the bound of 6 relied on
every active point being $d$ from every other, and two points of different colours being close is exactly what
you are looking for.

## Stretch

Write the general segment sweep, where segments can have any slope. The comparator must order segments by their
$y$ at the current sweep position, which changes as the line moves — so the ordered set has to be rebuilt or
updated at every event, and inserting a segment whose order depends on a moving quantity is the hard part.

Check it against the $O(n^2)$ pairwise test on 1,000 random inputs, including inputs with three segments meeting
at one point. That last case is where most implementations fail, and it is why the axis-aligned version in this
step exists.
