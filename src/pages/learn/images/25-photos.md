---
title: "Photos"
description: "Check your understanding of colour photos, filters on top of filters, pictures made out of others, and threads that share only what they read."
group: "Images"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 60
step: 25-photos
competency: "I can train a deeper network with filters on colour photos, make more examples out of the ones I have, and share the work among threads"
---

# Photos

**Read first:** [Photos](/ai/images/25-photos) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz A layer gets 16 pictures from the layer before, and has 32 filters of 3 × 3. How many weights are that, with the biases?
- [ ] 320
- [ ] 4,608
- [x] 4,640
- [ ] 5,120

Each filter has 9 weights for each of the 16 pictures, and a bias: 145. Times 32.
:::

::: quiz Why does each stage have fewer places but more filters?
- [ ] To save memory
- [x] It gets less important where something is, and more important what it is
- [ ] Pooling needs it
- [ ] So that the road fits

An edge can be anywhere. An ear, a wheel or a wing are many different things.
:::

::: quiz You train a network to read letters. Which change makes good new examples?
- [ ] Turning them over like in a mirror
- [x] Moving them by a few pixels
- [ ] Turning them upside down
- [ ] Mixing up the rows

A b in a mirror is a d, and an M upside down is a W. The answer has to stay right.
:::

::: quiz Eight threads learn from a batch together. What may they share without a lock?
- [x] The weights, as long as all of them only read them
- [ ] The slopes, since everyone only adds to them
- [ ] The memory for the graph
- [ ] Nothing at all

If two threads add to the same number at the same time, one of the two sums can get lost.
:::

## Predict

```zig
const row = [_]u8{ 1, 2, 3, 4 };
var out: [4]u8 = undefined;
for (&out, 0..) |*value, i| {
    const column = @max(0, @as(isize, @intCast(i)) - 1); // moved by 1 to the right
    value.* = row[@intCast(3 - column)]; // turned over
}
```

::: quiz What's in `out`?
- [ ] 4, 3, 2, 1
- [x] 4, 4, 3, 2
- [ ] 3, 2, 1, 1
- [ ] 1, 1, 2, 3

`column` is 0, 0, 1, 2, so it reads the places 3, 3, 2, 1. It looks as if the row was turned over first, and then moved to the right.
:::

## Fix it

```zig
for (param.slopes, own.slopes) |*sum, *slope| {
    sum.* += share * slope.*;
}
```

```text
error: 'crew.test.four helpers find the same slopes as one graph' failed:
       actual 0.0075882110329325535, not within absolute tolerance 0.000000000001 of expected 0.0037941055164662767
```

::: quiz The first batch is right, and every one after it is wrong. What's missing?
- [ ] A lock around the sum
- [x] `slope.* = 0`: the helpers still have the slopes of all batches before
- [ ] `share` has to be left out
- [ ] The threads have to be joined later

It would still learn, a bit like with momentum that never ends. A test with a single batch doesn't notice it. That's why this one runs two.
:::

## Build it

### Exercise

Build the step: the reader for the photos, the network with three stages, the varied photos, and the crew.

Then find out what each part is worth. Leave out one at a time: the road, the varied photos, the rate that goes down, and one of the three stages. Give each network the same number of rounds, and take 5,000 of the 50,000 photos to compare them.

Tests first: a photo that's turned over twice is the same again. With weights of 0 in the last layer of each road, a stage gives exactly what came out of its pooling. And one helper finds the same slopes as eight. Then make a table. Which part can you do without? And how much faster are eight helpers than one: eight times?

If you'd like more: give it twice as many filters in each stage. That's nearly four times the weights and the work. Let it learn overnight, with 30 rounds. How much better does it get? Draw a line with the work to the right and the mistakes upwards, for 4, 8 and 16 filters in the first stage. What would you expect for 32?

```sh
zig build test --summary all
```
