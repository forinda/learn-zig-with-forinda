---
title: "Which side, and what follows"
description: "Check your understanding of why a box check is exact for collinear points, what the half-open rule fixes, and why the convex test's real advantage is not its constant factor."
group: "Geometry"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 50-which-side
competency: "I can tell which side of a line a point falls on, exactly"
---

# Which side, and what follows

**Read first:** [Which side, and what follows](/contests/geometry/02-which-side) in Contests. This lesson checks
you understood it.

## Recall

::: quiz Why is a bounding-box check enough to decide whether a collinear point is on a segment?
- [ ] Because boxes are cheap
- [x] Because the point is already known collinear — on the line, inside the box means between the endpoints,
  with no distances or parameters needed
- [ ] Because the segment is axis-aligned
- [ ] It is not enough; it is an approximation

Which is why the function is three lines rather than a parametric solve.
:::

::: quiz What does the half-open rule in the ray cast fix?
- [ ] Segments with zero length
- [x] Vertices the ray passes exactly through, which would otherwise be counted twice or not at all — counting
  only edges with exactly one endpoint strictly above `p.y` treats each edge as containing its lower endpoint
- [ ] Points outside the bounding box
- [ ] Concave polygons

A vertex shared by two edges is then counted once when the edges go opposite ways and never when they go the
same way.
:::

::: quiz The convex test was 2.5× faster than the ray cast. Why is that not its real advantage?
- [ ] Because the measurement is unreliable
- [x] Because it can be turned into a binary search over the vertices, $O(\log n)$ per query, and the ray cast
  cannot — a constant factor is not the same kind of win
- [ ] Because the ray cast is more accurate
- [ ] Because 2.5× is within noise

Two and a half times is a constant; $\log n$ is not.
:::

::: quiz Why does checking "every edge turns the same way" fail on an L-shaped polygon?
- [ ] Because the polygon has a hole
- [x] Because a point outside it can still be to the left of several edges — convexity is the precondition for
  that test, not an optimisation of it
- [ ] Because the edges are axis-aligned
- [ ] Because the winding is clockwise

The top-right corner of the L is the example: outside, and left of several edges.
:::

## Predict

::: quiz A point sits exactly on a corner of a square. What do `inConvex` and `inPolygon` each return?

- [x] `boundary` from both — `inConvex` because the cross product is zero for two edges and `onSegment` confirms
  it, `inPolygon` because `onSegment` is checked before any crossing counting
- [ ] `inside` from one and `boundary` from the other
- [ ] `outside` from both
- [ ] Undefined

Agreement on corners is not automatic: the ray cast checks the boundary first precisely so that the half-open
rule never has to decide a case where the point *is* the vertex.
:::

## Fix it

::: quiz This convex test looks right and silently misclassifies one case. Which?

```zig
pub fn inConvex(polygon: []const Point, p: Point) Where {
    for (polygon, 0..) |a, i| {
        const b = polygon[(i + 1) % polygon.len];
        const c = g.cross(a, b, p);
        if (c < 0) return .outside;
        if (c == 0) return .boundary;
    }
    return .inside;
}
```

- [ ] Points strictly inside
- [x] A point on the **line** of an edge but beyond its endpoints — the cross product is zero there, and this
  calls it boundary without checking it is between them
- [ ] Points on a corner
- [ ] Clockwise polygons

For a square, a point far out along the line of the bottom edge gets `boundary` instead of `outside` — and only
if that edge is checked before one that would have returned `outside`. So it depends on vertex order, which is
how this survives testing.
:::

## Build it

```text
$ cd code/projects/contests/steps/50-which-side
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The two tests are compared on every point of a 25×25 grid around 300 random convex polygons, and the ray cast is
checked against the winding number.

### Exercise

Turn `inConvex` into the $O(\log n)$ binary search: pick the first vertex as a pivot, binary search for the wedge
containing the query point, then do one cross product against that wedge's far edge. Measure it against the
linear version at 200,000 vertices and report both. Check it against `inPolygon` on a grid before you trust the
timing.

Then handle the case the search has to special-case: a point in the wedge *behind* the pivot, outside the
polygon. Write that test first — it is the one case where a wrong implementation reports inside, and random
points inside the polygon's bounding box hit it rarely.
