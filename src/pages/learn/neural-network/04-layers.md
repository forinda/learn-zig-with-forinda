---
title: "Layers"
description: "Check your understanding of a layer as a matrix multiplication, why a bend is needed, hidden neurons, and counting weights."
group: "A neural network"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 04-layers
competency: "I can work out and check the mathematics a network learns with"
---

# Layers

**Read first:** [Layers](/projects/neural-network/04-layers) in Projects. This lesson checks you understood it.

## Recall

::: quiz In a layer's weight matrix, what is one column?
- [ ] One input's weights
- [x] One neuron: its weight for every input
- [ ] One example
- [ ] The biases

Each sum is the dot product of the inputs and one column.
:::

::: quiz What happens to a network with ten layers and no bend between them?
- [ ] It learns ten times more
- [ ] It overflows
- [x] It can do exactly what one layer can
- [ ] It always answers 0

The ten weight matrices could be multiplied into one, because grouping doesn't matter.
:::

::: quiz In the network for "exactly one", what does the second hidden neuron do?
- [ ] It counts how many inputs are true
- [x] It's silent until both are true, then takes the answer back down
- [ ] It checks the first neuron
- [ ] It holds the bias

relu(a + b - 1) is 0, 0, 0 and 1 for the four cases.
:::

::: quiz How many parameters does a layer with 24 inputs and 32 neurons have?
- [ ] 768
- [ ] 56
- [x] 800
- [ ] 24

24 × 32 = 768 weights, and a bias for each of the 32 neurons.
:::

## Predict

The second hidden bias is changed from -1 to 0:

```zig
@memcpy(hidden.biases, &[_]f32{ 0, 0 });
const answer = try exactlyOne(arena, 1, 1);
```

::: quiz What is `answer`?
- [ ] 0
- [ ] 2
- [x] -2
- [ ] -1

Both hidden neurons give 2 now, and 2 - 2 × 2 = -2.
:::

## Fix it

```zig
for (sums, l.weights.row(i)) |sum, w| sum += x * w;
```

```text
src/layer.zig:23:51: error: cannot assign to constant
            for (sums, l.weights.row(i)) |sum, w| sum += x * w;
                                                  ^~~
```

::: quiz How do you change the sums themselves?
- [ ] Make `sums` a var
- [x] Capture by pointer: `|*sum, w| sum.* += x * w`
- [ ] Return a new slice
- [ ] Use a while loop

A plain capture is a constant copy of the element. `*sum` is a pointer to it.
:::

## Build it

### Exercise

Two layers for "at least two of three" and for "all three or none", with weights chosen by hand. One of them needs only
one layer: which? Tests first, all eight cases each.

```sh
zig build test --summary all
```
