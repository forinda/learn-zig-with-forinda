---
title: "Do two segments cross?"
description: "Check your understanding of why the sign test alone is not enough, what three rows sharing the signs 0000 prove, and why a bool is the wrong return type."
group: "Geometry"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 51-intersection
competency: "I can tell which side of a line a point falls on, exactly"
---

# Do two segments cross?

**Read first:** [Do two segments cross?](/contests/geometry/03-intersection) in Contests. This lesson checks you
understood it.

## Recall

::: quiz Three rows of the table share the four signs `0000` and have three different answers. What does that
prove?
- [ ] That the signs were computed wrongly
- [x] That no sign test can distinguish them — collinear overlapping, collinear touching at one point, and
  collinear apart all look identical to the cross products
- [ ] That collinear segments always overlap
- [ ] That the cases are equivalent

Which is why the `onSegment` checks are four more of the ways two segments meet, not corner cases bolted on.
:::

::: quiz Rows 7 and 8 have all four signs non-zero and do not meet. What does that add?
- [ ] Nothing; they are the same as row 1
- [x] That non-zero signs are not sufficient either — the two pairs also have to **disagree**, and in those rows
  they do not
- [ ] That parallel segments never meet
- [ ] That the segments are too short

Zero signs are not the only trap.
:::

::: quiz Why is `bool` the wrong return type for a segment-intersection predicate?
- [ ] Because it cannot express an error
- [x] Because "how many points do these share" has the answers 0, 1 and infinity, and a bool has thrown the third
  away
- [ ] Because it is slower
- [ ] Because intersection is always partial

Deciding what the answer means is part of writing the predicate.
:::

::: quiz Why does the project check each of the eight cases with the segments named in both orders and with
endpoints reversed?
- [ ] For extra coverage
- [x] Because a predicate that depends on argument order is a real bug and an easy one to write — the four sign
  variables are not symmetric unless the code makes them so
- [ ] To test the sort
- [ ] Because the problem statement requires it

Four checks per case rather than one, for the same eight cases.
:::

## Predict

::: quiz What does `intersects` return when both segments are the single point `(2,2)`?

- [x] True — every cross product is zero, and `onSegment` of a degenerate segment containing that point holds, so
  the endpoint checks fire
- [ ] False, because a point is not a segment
- [ ] It crashes on a zero-length segment
- [ ] Undefined

A degenerate segment is a point, and most problems that produce them want it to count. The project tests it
explicitly rather than leaving it to be discovered.
:::

## Fix it

::: quiz This is the three-line version. Name an input where it is wrong.

```zig
pub fn intersects(a1: Point, a2: Point, b1: Point, b2: Point) bool {
    const d1 = sign(b1, b2, a1);
    const d2 = sign(b1, b2, a2);
    const d3 = sign(a1, a2, b1);
    const d4 = sign(a1, a2, b2);
    return d1 * d2 <= 0 and d3 * d4 <= 0;
}
```

- [ ] A proper crossing
- [x] Two collinear segments far apart — every sign is zero, so both products are zero, and it reports an
  intersection where there is none
- [ ] Parallel segments
- [ ] Perpendicular segments

Using `<= 0` to allow touching also allows every collinear case, including the ones that do not meet. Using
`< 0` instead rejects all the touching cases, which are three of the eight rows. Neither comparison is the
answer — the `onSegment` checks are.
:::

## Build it

```text
$ cd code/projects/contests/steps/51-intersection
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

Eight cases, each checked four ways, plus two cross-tests that each state the direction they are sound in.

### Exercise

Write the function that returns the intersection **point** of two segments as an exact rational — a numerator
and a denominator, no floats — and prove it by multiplying back. Decide what it does for the overlapping case
before you write it, since there is no single point to return.

Then count intersecting pairs for 4,000 segments two ways: the $O(n^2)$ loop above, and a version that first
bins segments by bounding box. Report both times, and the number of pairs the bins let you skip. Say whether the
bins helped — and if they did not, say what input would make them help.
