---
title: "Matrices as movement"
description: "Check your understanding of what a matrix does to a space, matrices in a row, flat spaces, and matrices that aren't square."
group: "Maths for AI"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 03-matrices-as-movement
competency: "I can say what a matrix does to a space, join several into one, and tell when something gets lost"
---

# Matrices as movement

**Read first:** [Matrices as movement](/ai/maths-for-ai/03-matrices-as-movement) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz Which of these can't a matrix do?
- [ ] Mirror the paper
- [ ] Press the paper onto a line
- [x] Bend a straight line into a curve
- [ ] Make the paper wider and lower at the same time

Straight lines stay straight, whatever the four numbers are. That's why a network needs something else between its matrices.
:::

::: quiz The determinant of a matrix is 0. What do you know?
- [ ] All its numbers are 0
- [ ] It does nothing
- [x] Different points end in the same place, so there's no way back
- [ ] It makes everything twice as large

The area gets 0 times as large: the paper is on a line, or even in a single point. The matrix in the example has no 0 in it at all.
:::

::: quiz A matrix makes a point 0.9 times as long. You use it 100 times. What's left?
- [ ] About 0.9 of the length
- [ ] About a third
- [ ] About a tenth
- [x] Nearly nothing, about 0.00003

0.9 to the power of 100. A network with many layers has exactly this problem.
:::

::: quiz A layer gets 784 numbers and gives 10. What shape is its matrix?
- [x] 10 rows and 784 columns
- [ ] 784 rows and 10 columns
- [ ] 784 rows and 784 columns
- [ ] 10 rows and 10 columns

The columns say how many go in, the rows how many come out. Each row is one neuron with 784 weights.
:::

## Predict

```zig
const down: Square = .{ .numbers = .{ .{ 1, 0 }, .{ 0, 0 } } };
const twice = down.times(2, down);
const point = twice.move(.{ 3, 2 });
```

::: quiz What is `point`?
- [ ] 3, 2
- [x] 3, 0
- [ ] 6, 0
- [ ] 0, 0

It puts everything straight down onto the level line. The second time there's nothing left to do: the shadow of a shadow is the same shadow.
:::

## Fix it

`first` takes 2 numbers and gives 3. `second` takes those 3 and gives 1. Someone wants one matrix for both:

```zig
const both = first.times(3, second);
```

```text
src/main.zig:78:33: error: expected type 'matrix.Matrix(2,3)', found 'matrix.Matrix(1,3)'
    const both = first.times(3, second); // so 2 in, 1 out
                                ^~~~~~
```

::: quiz What's right?
- [ ] `first.times(1, second)`
- [ ] Give `second` one more row of zeros
- [x] `second.times(2, first)`
- [ ] Use a loop, because matrices with different shapes can't be multiplied

`a.times(b)` does `b` first. So `second` stands in front: (1 × **3**) times (**3** × 2). The middle fits, and 1 × 2 is left: 2 numbers in, 1 out.
:::

## Build it

### Exercise

Build the step: `Matrix` with its shape in the type, the turn, the area and the way back. Then fold the paper.

Write a function `fold` that turns everything below 0 into 0, for each number of a point. Networks use it between their layers, and it's called **ReLU**. Take the paper from the `space` mode, turn it by 45 degrees, fold it, and draw it. Then turn it back, and look at what has become of the lines. Try some other angles as well.

Tests first: `fold` leaves a point alone if both numbers are above 0. Folding twice is the same as folding once. And show with three points that no matrix can do what `fold` does: halfway between two points doesn't stay halfway.

If you'd like more: `back` works only for two by two. Write one for any square matrix. Put the identity beside your matrix, and do the same to both until your matrix has become the identity: multiply a row by a number, take a multiple of one row away from another, or swap two rows. What has become of the other one is the way back. Test it with 100 matrices by chance, 5 × 5 each. And how do you notice that there's no way back, if rounding makes sure that nothing is ever exactly 0?

```sh
zig build test --summary all
```
