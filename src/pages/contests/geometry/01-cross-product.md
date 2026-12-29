---
title: "One number answers everything"
description: "The cross product's sign says which side, its magnitude is twice the area. Plus where an i64 reports the wrong sign, and where f64 actually breaks — measured, not asserted."
group: "Geometry"
order: 1
step: 49-cross-product
level: "warm-up"
---

# One number answers everything

Almost every geometry question a contest asks reduces to one number:

$$\text{cross}(o, a, b) = (a_x - o_x)(b_y - o_y) - (a_y - o_y)(b_x - o_x)$$

Its **sign** says whether going $o \to a \to b$ turns left, right, or does not turn. Its **magnitude** is twice
the area of the triangle. Which side of a line, whether two segments cross, the convex hull, the area of a
polygon: all of them are this, read differently.

<<< @/code/projects/contests/steps/49-cross-product/src/geometry.zig#cross

```text
the turn from (0,0) to (4,0) to each point
         point        cross   turn
  (  8,   3)           24   left
  (  8,   0)            0   straight
  (  8,  -3)          -12   right
  (  2,   0)            0   straight
  ( -4,   0)            0   straight
```

Look at the last two rows. Both are *straight*, including the one **behind** the start. The cross product says
collinear, not between — a distinction [step 51](/contests/geometry/03-intersection) has to handle and the most
common source of wrong segment-intersection code.

## Why the result is an i128

```text
cross product with coordinates at 2000000000
  in i128   16000000000000000000
  in i64    -2446744073709551616
  i64 maximum is 9223372036854775807, and the true answer is 1.7x that
```

The i64 version does not merely lose precision: it reports the **wrong sign**. Every question built on it —
which side, does it cross, is it on the hull — answers backwards.

Coordinates up to $10^9$ are routine in problem statements, so this is not a corner case. Widening to i128 is
not caution; it is the difference between right and wrong.

## Where floating point actually breaks

The usual advice is "don't use floating point for geometry". That advice is right, and the usual reason given
for it is wrong, so here is the measurement.

```text
a point one unit off the line y = x, tested two ways
     scale                  exact                       in f64   f64 verdict
       1e9            +1000000000                   1000000000   off the line
      1e12         +1000000000000                1000190509056   off the line
      1e15      +1000000000000000             1125899906842624   off the line
      1e16     +10000000000000000                            0   on the line (WRONG)
```

Every point here is off the line by exactly 1, and the exact column says so every time.

Read the f64 column carefully, because it is not a simple failure. At $10^9$ it is **exactly right**. At
$10^{12}$ and $10^{15}$ the *value* is wrong while the sign survives. At $10^{16}$ it collapses to zero and
reports a point on the line.

So the honest claim is not that f64 fails at contest coordinates — for a single cross product at $10^9$ it does
not. It is that f64 has a limit you would have to find and check, it is already returning wrong magnitudes three
orders of magnitude before the sign goes, and anything that **accumulates** — a shoelace sum over many
vertices — loses it far sooner. Exact arithmetic costs one widening and needs no limit.

## Area and distance

<<< @/code/projects/contests/steps/49-cross-product/src/geometry.zig#area

"Twice" is deliberate. The true area may be a half-integer, and returning the doubled value keeps the whole
computation exact. Divide at the very end, and only if you must.

<<< @/code/projects/contests/steps/49-cross-product/src/geometry.zig#distance

Squared, because the square root is where exactness is lost. Comparing distances, finding the closest pair,
testing whether a point is inside a circle: all of them work on the square. Take the root only when printing.

## In the project

The cross product is checked against the same determinant computed in floating point — but only at coordinates
below 1,000, where a double represents every product **exactly**. That is the point of the bound: any
disagreement is then a bug in the integer version rather than the float's rounding, which makes it a real test
instead of a comparison of two approximations.

The shoelace formula is checked against splitting the polygon into a triangle fan, which is a different
decomposition of the same quantity.

The project's files:

::: code-group
<<< @/code/projects/contests/steps/49-cross-product/src/geometry.zig [geometry.zig]
<<< @/code/projects/contests/steps/49-cross-product/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/geometry/01-cross-product) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
