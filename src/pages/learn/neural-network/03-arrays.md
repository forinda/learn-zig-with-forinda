---
title: "Arrays, as in NumPy"
description: "Check your understanding of shapes, views, broadcasting, axes, matrix multiplication, and the order of loops."
group: "A neural network"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 25
step: 03-arrays
competency: "I can work with arrays and tables of data without a library"
---

# Arrays, as in NumPy

**Read first:** [Arrays, as in NumPy](/projects/neural-network/03-arrays) in Projects. This lesson checks you understood it.

## Recall

::: quiz What does `m.row(1)` return?
- [ ] A copy of the row
- [x] A slice into the matrix's own memory, so writing to it changes the matrix
- [ ] A new matrix with one row
- [ ] The number of columns

A view costs nothing to make. NumPy's `a[1]` is one too.
:::

::: quiz Which shapes can be broadcast together?
- [ ] 4 × 3 and 1 × 4
- [x] 4 × 3 and 1 × 3
- [ ] 4 × 3 and 2 × 3
- [ ] 4 × 3 and 3 × 4

In each direction the sizes must be equal, or one of them 1. Rows: 4 and 1. Columns: 3 and 3.
:::

::: quiz A 5 × 24 matrix times a 24 × 32 one. What is the shape?
- [ ] 24 × 24
- [ ] 32 × 5
- [x] 5 × 32
- [ ] It can't be done

The inner sizes, 24 and 24, match and disappear. The outer ones are the answer.
:::

::: quiz Both ways of multiplying do the same number of multiplications. Why is one three times faster?
- [ ] It skips zeros
- [x] It reads and writes memory in order, along rows
- [ ] It uses f64
- [ ] It uses two threads

Going down a column jumps a whole row ahead each time.
:::

## Predict

```zig
const m: Matrix = try .from(arena, 2, 3, &.{ 1, 2, 3, 5, 6, 7 });
const means = try mean(arena, m, .down);
```

::: quiz What is in `means.data`?
- [ ] 2, 6
- [ ] 4
- [x] 3, 4, 5
- [ ] 6, 8, 10

`down` goes down the rows: the mean of 1 and 5, of 2 and 6, of 3 and 7. `across` would give 2 and 6.
:::

## Fix it

```zig
const stage_mean = matrix.mean(arena, watts, .down);
// ...
try matrix.zip(arena, watts, stage_mean, matrix.sub)
```

```text
src/main.zig:25:92: error: expected type 'matrix.Matrix', found '@typeInfo(@typeInfo(@TypeOf(matrix.mean)).@"fn".return_type.?).error_union.error_set!matrix.Matrix'
src/main.zig:25:92: note: cannot convert error union to payload type
src/main.zig:25:92: note: consider using 'try', 'catch', or 'if'
```

::: quiz What went wrong, and where?
- [ ] `zip` takes its matrices in the other order
- [x] `mean` can fail, and there's no `try` where it's called: `stage_mean` is an error or a matrix
- [ ] `mean` returns the wrong shape
- [ ] `watts` must be a var

The error shows up where the value is used, not where the `try` is missing. Read `error_set!matrix.Matrix` as "an error, or a Matrix".
:::

## Build it

### Exercise

`spread(arena, m, axis)`: the standard deviation of each column or row (`np.std`, dividing by `n`), built from `mean`
and `zip`. Then `standardise`: take away each column's mean and divide by its spread, so every column has mean 0 and
spread 1. Networks learn better from numbers like that. Tests first, and decide what a column of equal numbers gives.

```sh
zig build test --summary all
```
