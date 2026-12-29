---
title: "Which side, and what follows"
description: "A convex polygon can be tested by checking every edge turns the same way. An arbitrary one cannot — it needs a ray cast, whose only difficulty is vertices the ray passes exactly through."
group: "Geometry"
order: 2
step: 50-which-side
level: "standard"
---

# Which side, and what follows

One cross product answers "which side of this line" for one line. A polygon is many lines, and that is where the
interesting distinction appears.

## Collinear is not between

<<< @/code/projects/contests/steps/50-which-side/src/side.zig#online

```text
the segment from (0,0) to (4,4)
         point   collinear   on the segment
  (  2,   2)         yes   yes
  (  0,   0)         yes   yes
  (  4,   4)         yes   yes
  (  6,   6)         yes   no
  ( -2,  -2)         yes   no
  (  2,   3)          no   no
```

The cross product cannot tell rows 4 and 5 from rows 1–3. The bounding-box check is what adds "between", and
since the point is **already known collinear**, a box test is exact — no distances, no parameters, no division.

That last clause is the reason this is three lines rather than a parametric solve.

## A convex polygon

<<< @/code/projects/contests/steps/50-which-side/src/side.zig#convex

Every edge of a counter-clockwise convex polygon has the interior on its left, so a point is inside exactly when
every edge turns left towards it.

A zero means the point is on that edge's **line** — and being on the line of an edge is only "on the boundary" if
it is also between the endpoints, which is why `onSegment` is needed rather than just the sign.

## Any polygon

<<< @/code/projects/contests/steps/50-which-side/src/side.zig#ray

```text
an L-shaped polygon, drawn by what is inside it
  ++++++..........
  ++##++..........
  ++##++..........
  ++##++..........
  ++##++++++++++..
  ++##########++..
  ++++++++++++++..
  ## inside, ++ boundary, .. outside
```

Checking that every edge turns the same way would call the top-right corner inside: it is to the left of several
edges. **Convexity is the precondition for that shortcut, not an optimisation of it.**

The whole difficulty of the ray cast is vertices the ray passes exactly through, which would otherwise be counted
twice or zero times. The fix is the half-open rule: an edge counts only if exactly one endpoint is **strictly
above** `p.y`. That treats each edge as containing its lower endpoint and not its upper one, so a vertex shared
by two edges is counted once when the edges go opposite ways and never when they go the same way — which is
exactly right.

And the crossing test itself is a cross product, so there is no division and no floating point.

## What the convex version is actually worth

```text
2000 points against a 200000-vertex convex polygon
  every edge turns left       366.1 ms   1093 inside
  ray cast                    939.2 ms   1093 inside
```

Both are $O(n)$ per query and both give the same answer. The ray cast costs about $2.5\times$ more here, because
it does an `onSegment` check per edge as well as the cross product, while the convex version returns the moment
any edge turns the wrong way.

But that constant is **not** the reason to prefer the convex test. The reason is that it can be turned into a
binary search over the vertices — $O(\log n)$ per query — and the ray cast cannot. Two and a half times is a
constant; $\log n$ is not.

## In the project

Two cross-tests, and the second one has a story.

The convex test and the ray cast are compared on **every point of a $25 \times 25$ grid** around 300 random
convex polygons — the grid rather than random points, so the boundary and corner cases are all visited rather
than hoped for.

The ray cast is then checked against the **winding number**, computed by summing signed angles. An earlier
version of that test cast a second ray half a unit above the point instead, which seemed like a neat way to
dodge the vertex question. It tests a *different point*, not the same point with a shifted ray, and it disagreed
wherever the point sat just below an edge. The failure was in the test, and the comment in the code says so.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/50-which-side/src/side.zig [side.zig]
<<< @/code/projects/contests/steps/50-which-side/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/geometry/02-which-side) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
