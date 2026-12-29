---
title: "Geometry: practice"
description: "Six problems, every one a cross product read differently — including Pick's theorem, which counts the integer points inside a polygon without looking at any of them."
sidebar: "false"
step: 54-practice
---

# Geometry: practice

Six problems. Every one is a cross product read differently — which is the claim [stage 9 opened
with](/contests/geometry/01-cross-product), and these are the evidence for it.

The tests are the problem statements. Write the function, run `zig build test`, and compare with the reference
solution only after yours passes.

```text
$ cd code/projects/contests/steps/54-practice
$ zig build test
```

## 1. The area of a polygon

<<< @/code/projects/contests/steps/54-practice/src/problems.zig#area

Returning the **doubled** area and letting the caller decide how to present it keeps the whole computation in
integers. A function returning `f64` here has thrown away exactness for the convenience of one division — and a
unit right triangle, with area $\tfrac12$, is the smallest input that shows why.

## 2. Integer points inside a polygon

<<< @/code/projects/contests/steps/54-practice/src/problems.zig#lattice

**Pick's theorem:** $A = I + \tfrac{B}{2} - 1$, so $I = A - \tfrac{B}{2} + 1$.

The boundary count is $\sum \gcd(|dx|, |dy|)$ over the edges, because an edge from one lattice point to another
passes through exactly that many.

Both answers come from the doubled area and a gcd, with **no searching at all**. That is the point: counting the
points directly is $O(\text{area})$, and an area of $10^{18}$ is one line of input. Note also that step 38's gcd
turns up here, in a problem that looks nothing like number theory.

Cross-checked against testing every point in the bounding box, for 400 random convex polygons.

## 3. Is the point inside?

Step 50's ray cast. The reference is two lines, and the work was done in the step.

## 4. Do any two segments touch?

Step 51's predicate over every pair, which is the right answer when $n$ is small and the wrong one when it is
not — [step 53](/contests/geometry/05-sweep) is the other answer.

## 5. Hull statistics

<<< @/code/projects/contests/steps/54-practice/src/problems.zig#perimeter

The perimeter itself needs square roots and is therefore not exact. Returning squared edge lengths lets the
caller add roots at the end if a problem really wants a length — and most do not, because **comparing**
perimeters does not need them either.

## 6. The closest pair

Step 53's sweep. One line, and the measurement that matters is in the step.

## In the project

```text
$ zig build run -Doptimize=ReleaseFast
area of a 4x4 square                   16
area of a unit right triangle           1/2   (whole: no)
integer points inside it / on it       9 / 16
is (2,2) inside the square?            inside
do those two segments touch?           yes
hull of 5 points: 4 vertices, area 36
its squared diameter                    72
closest pair, squared                     5
```

Every line is checkable by hand. A $4 \times 4$ square has 9 interior lattice points ($1..3$ by $1..3$) and 16 on
its boundary; a $6 \times 6$ square has area 36 and a squared diagonal of 72; and $(50,50)$ to $(52,51)$ is
$4 + 1 = 5$.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/54-practice/src/problems.zig [problems.zig]
<<< @/code/projects/contests/steps/54-practice/src/main.zig [main.zig]
:::
