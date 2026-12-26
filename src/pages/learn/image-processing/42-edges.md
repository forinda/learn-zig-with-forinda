---
title: "Edges"
description: "Check your understanding of slopes in a photo, arrows across an edge, ridges, and lines with two limits."
group: "Image processing"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 50
step: 42-edges
competency: "I can find the outlines in a photo, one pixel wide, without noise and without gaps"
---

# Edges

**Read first:** [Edges](/maths/image-processing/42-edges) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz The weights of a Sobel filter add up to 0. What does it give on an even grey surface?
- [x] 0, whatever grey it is
- [ ] The grey itself
- [ ] Black on the left and white on the right
- [ ] A little noise

It only answers how much something changes. Where nothing changes, there's nothing to report.
:::

::: quiz The arrow of a pixel points straight up. What's the edge like there?
- [ ] It goes up and down, and it's brighter on the right
- [ ] It goes left and right, and it's brighter below
- [x] It goes left and right, and it's brighter above
- [ ] There's no edge

The arrow points to where it gets brighter, and so always **across** the edge, never along it.
:::

::: quiz Why does each pixel look at its neighbours in the direction of the arrow?
- [ ] There are only two neighbours
- [ ] To find out which one is brighter
- [ ] To close the gaps
- [x] Across the edge there should be only one left, the steepest

The neighbours along the edge belong to the same line, and they should stay.
:::

::: quiz What are the two limits for?
- [ ] One for bright photos and one for dark ones
- [x] A line has to begin at a steep place, but then it may go on where it's less steep
- [ ] One for the slope to the right, and one for the slope down
- [ ] The first is for the blur

So noise doesn't start any lines, and an outline isn't broken off wherever it gets a little weaker.
:::

## Predict

```zig
// 5 x 3 pixels, and each row is the same:
//   0  0  1  1  1
const slope: Slope = try .of(gpa, plane);
std.debug.print("{d} {d} {d}", .{ slope.right.at(1, 1), slope.right.at(2, 1), slope.right.at(3, 1) });
```

::: quiz What does it print?
- [ ] `0 1 0`
- [x] `4 4 0`
- [ ] `0 4 0`
- [ ] `1 1 1`

Right neighbour minus left neighbour is 1 for both pixels beside the edge, and the weights 1, 2 and 1 add up to 4. So the slope is two pixels wide, although the edge is sharp.
:::

## Fix it

```zig
const before = steep.at(column - dx, row - dy);
const after = steep.at(column + dx, row + dy);
if (here >= before and here >= after) value.* = here;
```

```text
error: 'edges.test.of two equally steep pixels, one stays' failed:
       slices differ. first difference occurs at index 2 (0x2)
```

::: quiz Most lines are fine. But a sharp, straight edge gives a line that's two pixels wide. Why?
- [ ] `dx` and `dy` are swapped
- [ ] The blur is too wide
- [x] The two pixels beside the edge are equally steep, and with `>=` on both sides, both stay
- [ ] `before` and `after` should be added up

It needs a rule for a tie. With `>` on one side and `>=` on the other, exactly one of the two stays. And as sums of fractions are never quite equal, a tiny difference has to count as a tie as well.
:::

## Build it

### Exercise

A cartoon. Take the photo with [fewer brightnesses](/maths/image-processing/39-brightness-and-contrast#a-table-of-256-answers), four instead of 256, blur it a little first, and draw the edges over it in black.

Tests first: the table for four brightnesses only has four different answers, a photo in a single colour gets no lines at all, and everywhere that isn't an edge, the colour is the one from the photo with few brightnesses.

```sh
zig build test --summary all
```

## Stretch

Old photos are brown. Make one: first grey, and then mix it with colour, dark brown for black and pale yellow for white. Which function from [Half the light](/maths/colour/24-half-the-light) does nearly all of it?
