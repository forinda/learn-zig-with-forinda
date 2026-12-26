---
title: "Move, scale, turn"
description: "Check your understanding of the 2 × 2 matrix: its two arrows, several changes in one, their order, and the determinant."
group: "Transforms"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 12-move-scale-turn
competency: "I can scale, turn, mirror and slant a drawing with one matrix, in the right order"
---

# Move, scale, turn

**Read first:** [Move, scale, turn](/maths/transforms/12-move-scale-turn) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz What does the first column of a 2 × 2 matrix say?
- [ ] How much wider the drawing gets
- [x] Where the arrow 1, 0 ends
- [ ] What happens to x, and the second what happens to y
- [ ] Where the drawing is

And the second column is where 0, 1 ends. Every other point follows from those two.
:::

::: quiz A matrix has the columns 0, 1 and -1, 0. What does it do?
- [ ] It mirrors
- [ ] It makes everything flat
- [x] It turns by 90 degrees, counterclockwise
- [ ] Nothing

"One across" now points up, and "one up" points to the left. That's a quarter turn.
:::

::: quiz What does `turn.after(scale)` do to a drawing?
- [x] First it scales, and then it turns
- [ ] First it turns, and then it scales
- [ ] Both at the same time, so the order doesn't matter
- [ ] It turns only the parts that got larger

It's written from right to left, as the point meets the nearest matrix first. The other order usually gives another picture.
:::

::: quiz The determinant of a matrix is -2. What do you know?
- [ ] The drawing is turned by 2 degrees
- [ ] The drawing gets smaller
- [x] Areas are twice as large, and the drawing is mirrored
- [ ] The drawing is flat

The number is the change of the area, and the minus is the mirror. Flat would be 0.
:::

## Predict

```zig
const m: Matrix = .{ .across = .{ .x = 2, .y = 1 }, .up = .{ .x = 0, .y = 3 } };
const p = m.apply(.{ .x = 2, .y = 1 });
```

::: quiz What is `p`?
- [ ] 4, 3
- [x] 4, 5
- [ ] 5, 3
- [ ] 2, 4

2 of the first arrow is 4, 2. Add 1 of the second, 0, 3, and you're at 4, 5.
:::

## Fix it

```zig
pub fn after(m: Matrix, first: Matrix) Matrix {
    return .{ .across = first.apply(m.across), .up = first.apply(m.up) };
}
```

```text
error: 'matrix.test.one matrix for two steps gives the same as two steps' failed:
       actual -4.0000005, not within absolute tolerance 0.0001 of expected -2.0000002
```

::: quiz Turning alone works and scaling alone works. Together they come out wrong. Why?
- [ ] The rounding errors add up
- [ ] The columns are rows
- [x] It does them in the wrong order: `m` first
- [ ] Two matrices can't be put into one

The arrows must go through `first`, which are its columns already, and then through `m`: `m.apply(first.across)`. With two turns you'd never notice, because their order doesn't matter.
:::

## Build it

### Exercise

A forest from one tree. Draw a tree from two or three triangles, and then draw it ten times, each with its own matrix and its own place: some wide, some tall,
some mirrored, some leaning in the wind. Let a wave from [Waves](/maths/angles/05-waves) change the slant, a little later for each tree, so that the wind runs through
the forest. Tests first: a slant doesn't move the foot of the tree, a mirrored tree has an area below 0, and a slant leaves the area as it is.

```sh
zig build test --summary all
```

## Stretch

Undo it. For a matrix with a determinant that isn't 0, there's another one that takes every point back. Find it by yourself: which two arrows must it have, so that
`back.after(m)` is `same`? Start with a scale, then a turn, then a slant, and only then look for a rule for all of them. The determinant is in it. Test it with twenty matrices, and
decide what your function returns when there's no way back.
