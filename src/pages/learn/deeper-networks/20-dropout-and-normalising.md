---
title: "Dropout and normalising"
description: "Check your understanding of neurons that are switched off, numbers that fade or stick, and layers that are kept in range."
group: "Deeper networks"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 20-dropout-and-normalising
competency: "I can use dropout and layer normalisation, and measure whether they help"
---

# Dropout and normalising

**Read first:** [Dropout and normalising](/ai/deeper-networks/20-dropout-and-normalising) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz Dropout switches off 20% of the neurons. What happens to the others while learning?
- [ ] Nothing
- [x] They're multiplied by 1.25
- [ ] They're multiplied by 0.8
- [ ] They're multiplied by 5

1 / (1 − 0.2). So the sum stays the same on average.
:::

::: quiz You ask a trained network the same question twice, and get two different answers. What did somebody forget?
- [ ] To set the seed
- [x] To switch off dropout when the network is used
- [ ] To level the layers
- [ ] To shuffle the rows

While learning, it should be a different network each time. When it's used, all neurons are there.
:::

::: quiz The weights are half as large as they should be. How large are the numbers after ten layers, roughly?
- [ ] Half as large
- [ ] A tenth as large
- [x] A thousandth as large
- [ ] Just as large

They halve with each layer, and 0.5 to the power of 10 is about 0.001.
:::

::: quiz Layer normalisation gets the rows 1, 2, 3 and 10, 20, 30. What comes out?
- [ ] The second one is ten times as large
- [x] Twice the same
- [ ] 0, 0, 0 for both
- [ ] That depends on the other rows of the batch

The second row is only stretched, and that's just what gets taken away.
:::

## Predict

```zig
const ones: Grid = try .init(arena, 1, 1000);
@memset(ones.values, 1);
const out = graph.at(try dropout(&graph, random, try graph.leaf(ones), 0.75)).values;
```

::: quiz Which numbers are in `out`, and what's their mean, roughly?
- [ ] 0 and 1, and the mean is 0.25
- [x] 0 and 4, and the mean is 1
- [ ] 0 and 1.33, and the mean is 0.33
- [ ] 0 and 4, and the mean is 4

A quarter of them stays, four times as large.
:::

## Fix it

```zig
for (mask.values) |*m| m.* = if (random.float(f64) < off) 0 else 1;
```

```text
error: 'steady.test.dropout leaves the average as it was' failed:
       actual 1, not within absolute tolerance 0.000000000001 of expected 1.25
```

::: quiz This network learns all right. Where does the mistake show?
- [ ] Nowhere
- [ ] In the slopes: they're wrong
- [x] When it's used: all neurons are there, and each layer gets larger sums than it ever saw while learning
- [ ] The loss goes up

The neurons that stay have to be made larger, by `1 / (1 - off)`. Otherwise, learning and using are two different things.
:::

## Build it

### Exercise

Build the step: dropout, levelling with its slopes, and a network that has both.

Then put them to the test. Take 60 points of the half moons to learn from, 200 to choose with, and 1000 to report. Try dropout with 0%, 20% and 50%, levelling on and off, and [weight decay](/ai/deeper-networks/19-batches-and-adam) on and off. That makes 12 networks. Let each of them learn with five different seeds.

Tests first: the same seed gives the same result, and no row is in two parts. Then make a table with the mean and the spread over the five seeds. Which one do you choose? And how much of the lead is left on the 1000 others?

If you'd like more: leave dropout on while the network is used, and ask it the same question 100 times. The answers differ. For points in the middle of a half moon, they hardly do, but between the two, and far away from everything, they do. So the spread tells you how unsure the network is. Draw a map of it. Is it more honest than the probability that the network gives by itself? Ask it about a place far outside, where it has never seen a point.

```sh
zig build test --summary all
```
