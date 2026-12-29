---
title: "One number answers everything"
description: "Check your understanding of what the cross product's sign and magnitude each mean, why an i64 result is wrong rather than imprecise, and where f64 really breaks."
group: "Geometry"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 49-cross-product
competency: "I can avoid floating-point error by staying in integers"
---

# One number answers everything

**Read first:** [One number answers everything](/contests/geometry/01-cross-product) in Contests. This lesson
checks you understood it.

## Recall

::: quiz What do the sign and the magnitude of the cross product each tell you?
- [ ] The sign gives the distance and the magnitude the angle
- [x] The sign says which way the path turns; the magnitude is twice the triangle's area
- [ ] Both say the same thing
- [ ] The sign says whether the points are distinct

One number answering two questions, which is why nearly all of this stage is it.
:::

::: quiz At coordinates of $2 \times 10^9$, the i64 cross product gave $-2446744073709551616$ where the true value
is $1.6 \times 10^{19}$. What is the consequence?
- [ ] A small loss of precision
- [x] The **wrong sign**, so every question built on it — which side, does it cross, is it on the hull — answers
  backwards
- [ ] A crash
- [ ] Nothing, since only the sign matters

Which is why only the sign mattering makes it worse, not better.
:::

::: quiz At what scale did f64 first report a point as being *on* a line it is one unit off?
- [ ] $10^9$
- [ ] $10^{12}$
- [x] $10^{16}$ — at $10^9$ it is exactly right, and at $10^{12}$ and $10^{15}$ the value is wrong while the sign
  survives
- [ ] It never does

So the argument for integers is not that f64 fails at contest coordinates. It is that it has a limit you would
have to find and check.
:::

::: quiz Why does `doubleArea` return twice the area rather than the area?
- [ ] To avoid negative values
- [x] Because the true area may be a half-integer, and doubling keeps the whole computation in integers
- [ ] Because the formula is faster that way
- [ ] To match the cross product's units

A triangle with legs of 1 has area $\tfrac12$, and halving inside the function would lose it.
:::

## Predict

::: quiz The project's cross-test compares against floating point but restricts coordinates to below 1,000. Why
that bound?

- [x] Because a double represents every product exactly at that size, so any disagreement is a bug in the
  integer version rather than the float's rounding
- [ ] To keep the test fast
- [ ] Because larger values overflow
- [ ] Because the formula only works for small inputs

Without the bound it would be a comparison of two approximations, which proves nothing about either.
:::

## Fix it

::: quiz This cross product compiles and is wrong. Where?

```zig
pub fn cross(o: Point, a: Point, b: Point) i128 {
    return (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x);
}
```

- [ ] The terms are in the wrong order
- [x] The subtractions and products happen in i64 before anything widens — the return type does not change where
  the arithmetic occurs, so it overflows exactly as before
- [ ] It needs `@as(i128, ...)` on the result
- [ ] Nothing

The most dangerous version of this bug, because the signature says i128 and reads as if the problem has been
handled. Each operand has to be widened before the multiply.
:::

## Build it

```text
$ cd code/projects/contests/steps/49-cross-product
$ zig build test
$ zig build run -Doptimize=ReleaseFast
```

The cross product is checked against an exact floating-point determinant at small coordinates, and the shoelace
formula against a triangle fan.

### Exercise

Find the exact coordinate at which the i64 version first reports a wrong sign, by search. Then work out the bound
from the formula and check whether your search agrees with it.

Then write `pointInCircle(a, b, c, p)` — whether `p` lies inside the circle through three points — as the sign of
a $4 \times 4$ determinant, with no square roots and no division. Say what integer width you need for coordinates
up to $10^6$ before you write it: the entries are squares of differences, so the products grow faster than you
might expect, and getting that wrong is this step's lesson applied.
