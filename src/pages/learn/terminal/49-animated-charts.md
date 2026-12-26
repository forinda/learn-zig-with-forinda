---
title: "Animated charts"
description: "Check your understanding of round numbers on an axis, a ring of the last numbers, and bars that glide."
group: "Terminal"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 49-animated-charts
competency: "I can draw charts in a terminal that follow running numbers and have an axis you can read"
---

# Animated charts

**Read first:** [Animated charts](/maths/terminal/49-animated-charts) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz The numbers go from 0 to 340, with about five steps. Which step do you take?
- [ ] 68
- [ ] 50
- [x] 100
- [ ] 70

340 / 5 = 68. The next one of 10, 20, 50, 100 that's large enough is 100.
:::

::: quiz A ring has 60 places. Where does the 130th number go, if the first one went to place 0?
- [ ] Place 130
- [x] Place 9
- [ ] Place 10
- [ ] Place 0

It's number 129, counted from 0, and 129 mod 60 = 9.
:::

::: quiz Which place holds the oldest number, once the ring is full?
- [ ] Always place 0
- [ ] The one before the newest
- [ ] The one with the smallest number
- [x] The one after the newest, where the next one will go

That's the whole point: the next number takes the place of the oldest.
:::

::: quiz Why should bars glide to their new heights?
- [x] So that your eye can follow which bar went where
- [ ] It's less work for the terminal
- [ ] The numbers get more exact
- [ ] Because eighths can't jump

It should be short, though. A chart that's always on its way never shows the truth.
:::

## Predict

```zig
var ring: Ring(3) = .{};
for ([_]f32{ 5, 6, 7, 8, 9 }) |number| ring.push(number);
std.debug.print("{any}\n", .{ring.numbers});
```

::: quiz What's in the memory of the ring?
- [ ] `{ 7, 8, 9 }`
- [x] `{ 8, 9, 7 }`
- [ ] `{ 5, 6, 7 }`
- [ ] `{ 9, 8, 7 }`

8 takes the place of 5, and 9 that of 6. `all` would give 7, 8, 9, in the right order.
:::

## Fix it

```zig
const len = @min(ring.count, size);
for (buffer[0..len], 0..) |*number, i| number.* = ring.numbers[i % size];
```

```text
error: 'chart.test.a ring keeps the last ones, in order' failed:
expected: 6, 7, 8, 9
found:    8, 9, 6, 7
```

::: quiz At first the chart is right. After a while there's a jump in it that moves from left to right. Why?
- [ ] The ring is too small
- [ ] `len` is wrong
- [ ] `push` overwrites the newest number
- [x] It begins at place 0, and not at the oldest number

As long as the ring isn't full, the oldest one is at place 0. After that, it moves on by one with each new number. So begin at `ring.count - len`.
:::

## Build it

### Exercise

Two lines in one chart, for the numbers of two programs, say how much was sent and how much was received. Read two numbers from each line. Both share the axis, and each has its own colour. Where both go through the same character, the second one wins.

Tests first: the axis fits both. With `.none`, there are still two lines, and each has its name at the right end, so that you can tell them apart without colours. And a line with only one number in it is skipped.

```sh
zig build test --summary all
```

## Stretch

The ring has 180 × 60 points, however large it is. With 200 columns, it gets holes. How many points does it need, so that no letter is left out? And can you find it out without trying?
