---
title: "What a matrix is"
description: "Check your understanding of matrices: rows, columns, shapes, multiplying by hand, and which sizes fit."
group: "Transforms"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 12-what-a-matrix-is
competency: "I can multiply matrices by hand, and say which sizes fit and what a row and a column mean"
---

# What a matrix is

**Read first:** [What a matrix is](/maths/transforms/12-what-a-matrix-is) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz A matrix has 4 rows and 3 columns. What's its shape?
- [ ] 3 × 4
- [x] 4 × 3
- [ ] 12
- [ ] 7

Rows first, then columns. It holds 12 numbers, but so does a 3 × 4 one.
:::

::: quiz Which of these can be multiplied?
- [ ] (2 × 3) times (2 × 3)
- [x] (2 × 3) times (3 × 1)
- [ ] (3 × 1) times (2 × 3)
- [ ] (3 × 2) times (3 × 2)

The two numbers in the middle must be the same: 3 and 3. The answer is 2 × 1, the two on the outside.
:::

::: quiz Where does the number in row 2, column 1 of the answer come from?
- [ ] Column 2 of the left matrix and row 1 of the right one
- [x] Row 2 of the left matrix and column 1 of the right one
- [ ] The two numbers in row 2, column 1, multiplied
- [ ] All the numbers of both matrices

Multiply them pair by pair and add up. It's one dot product for each number of the answer.
:::

::: quiz What do you get when you multiply a matrix by the list 1, 0?
- [ ] Its first row
- [x] Its first column
- [ ] The same matrix
- [ ] Zeros

It's one of the first column and none of the second. In the café: one coffee, no cocoa.
:::

## Predict

```zig
const m: Table(2, 2) = .{ .cells = .{ .{ 2, 1 }, .{ 0, 3 } } };
const v = m.apply(.{ 4, 5 });
```

::: quiz What is `v`?
- [ ] 8, 15
- [x] 13, 15
- [ ] 8, 19
- [ ] 12, 15

The first row gives 2 × 4 + 1 × 5 = 13, and the second gives 0 × 4 + 3 × 5 = 15.
:::

## Fix it

```zig
for (0..columns) |k| out.cells[r][c] += m.cells[r][k] * other.cells[c][k];
```

```text
error: 'table.test.times: each column is an order of its own' failed:
       slices differ. first difference occurs at index 0 (0x0)
```

::: quiz `apply` is right, but `times` isn't. What's wrong?
- [ ] The sum should start at 1
- [ ] `r` and `c` are the wrong way round in `out`
- [x] It goes along a row of `other` and not down a column
- [ ] `k` should count the rows

Down a column, the row changes: `other.cells[k][c]`. With a matrix that's the same when you swap its rows and columns, like the identity, you'd never notice.
:::

## Build it

### Exercise

Build your own café, or something else with a recipe: parts for bicycles, or planks for furniture. At least three things to make and four ingredients. Write the needs, the orders for a week and the prices as matrices, and
print a table with the shopping list for each day and what it costs. First work out one number by hand and write it down as a test. Then test that all the prices for the week
come out the same whichever product you do first: (prices × needs) × orders, or prices × (needs × orders).

```sh
zig build test --summary all
```
