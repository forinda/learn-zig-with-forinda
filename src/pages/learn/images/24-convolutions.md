---
title: "Convolutions"
description: "Check your understanding of filters that slide, weights that are used at every place, and what pooling throws away."
group: "Images"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 50
step: 24-convolutions
competency: "I can build a network with filters and pooling, count its weights, and test whether it copes with pictures that move"
---

# Convolutions

**Read first:** [Convolutions](/ai/images/24-convolutions) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz How many numbers does a layer of 16 filters with 3 × 3 weights have, if the picture has a single layer?
- [ ] 48
- [ ] 144
- [x] 160
- [ ] 12,544

16 × (9 + 1). The size of the picture doesn't matter.
:::

::: quiz A picture has 32 × 32 pixels. How large is it after a filter of 3 × 3 without an edge, and then pooling?
- [ ] 16 × 16
- [x] 15 × 15
- [ ] 30 × 30
- [ ] 10 × 10

30 × 30 after the filter, and half of that after pooling.
:::

::: quiz Why does a network with filters need fewer examples of the same thing at different places?
- [ ] It has more weights
- [ ] Pooling remembers the places
- [x] The same weights are used everywhere, so what they learn at one place counts for all
- [ ] It moves the pictures to the middle first

A plain network has other weights for each place, and has to learn it again there.
:::

::: quiz Of the four numbers 3, 9, 1, 4, pooling keeps the 9. The slope that comes back is 0.5. Who gets it?
- [ ] Each of them gets 0.125
- [ ] Each of them gets 0.5
- [x] The 9 gets 0.5, the others 0
- [ ] Nobody, pooling has no weights

If you change the 3 a little, the result stays 9. So its slope is 0.
:::

## Predict

```zig
// Pixels: 0 0 1 1 in each of the three rows. No edge.
@memcpy(filter.values, &[_]f64{ -1, 0, 1, -1, 0, 1, -1, 0, 1, -2 });
const out = graph.at(try graph.relu(try graph.slide(x, w, .{ .high = 3, .wide = 4 }, 0))).values;
```

::: quiz What's in `out`?
- [x] 1, 1
- [ ] 3, 3
- [ ] 1, 1, 0, 0
- [ ] 0, 0

There are two places. At both, the left column has zeros and the right one ones, so the sum is 3. The bias takes away 2.
:::

## Fix it

```zig
w.slopes[p.weight] = products(slopes, x.values[from..][0..p.wide]);
```

```text
error: 'graph.test.the slopes of filters agree with the measured ones' failed:
       actual 0, not within absolute tolerance 0.0000001 of expected 0.939207306194234
```

::: quiz What's wrong?
- [ ] The weight and the slope are swapped
- [x] It has to be `+=`: each weight is used at every place, and all those slopes add up
- [ ] There's a bias missing
- [ ] `products` calculates the wrong thing

This way, only the last row that a weight touches counts. The filters would still learn something, only badly. Without a test, you might never notice.
:::

## Build it

### Exercise

Build the step: `slide` and `pool` with their slopes, and the network with eight filters.

Then find out where its weakness for moved digits comes from. Compare three ways to do something about it. First, learn from pictures that are moved by up to 3 pixels, drawn anew each time. Second, a second layer of filters with another pooling. Third, 32 filters instead of 8.

Tests first: moved by 0, a picture stays the same, and moved by 28, it's empty. And the slopes of your second layer agree with measured ones. Then make a table for moves from 0 to 6 pixels. Which way helps most? And which one costs most time?

If you'd like more: not every filter has to be 3 × 3. Make the size a number that you can choose, and try 5 × 5. How many weights are that? Two layers of 3 × 3 also see 5 × 5 pixels of the picture. Count their weights and compare. Which of the two reads digits better, and which one is faster?

```sh
zig build test --summary all
```
