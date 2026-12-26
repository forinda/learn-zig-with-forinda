---
title: "Residual connections"
description: "Check your understanding of slopes that vanish, layers that only add something, and what the road costs."
group: "Deeper networks"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 21-residual-connections
competency: "I can train a network with dozens of layers, and show where its slopes vanish without residual connections"
---

# Residual connections

**Read first:** [Residual connections](/ai/deeper-networks/21-residual-connections) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz A plain network with 40 layers has a high loss even on the rows it learned from. What is it?
- [ ] Overfitting
- [x] It can't learn: the slopes and the numbers don't get through
- [ ] It has too few weights
- [ ] The rows aren't shuffled

An overfitting network would be excellent on what it learned.
:::

::: quiz Each layer multiplies the slope by 0.5. How much of it arrives after 10 layers?
- [ ] A half
- [ ] A tenth
- [ ] A twentieth
- [x] About a thousandth

0.5 to the power of 10 is 1 / 1024. It gets multiplied, not subtracted.
:::

::: quiz Why does the slope get through with `x + f(x)`?
- [ ] f gets larger
- [x] A plus passes the slope on unchanged, so there's a way past every layer
- [ ] The layers have fewer weights
- [ ] The slope is made larger on purpose

The slope is 1 + f'(x). The 1 stays, whatever f does.
:::

::: quiz What does a layer with a road have to learn if it isn't needed?
- [ ] To copy its input
- [x] Nothing: weights of 0 are enough
- [ ] To be switched off
- [ ] That's not possible

Then f(x) is 0, and out = x. A plain layer would have to copy its input through a bend.
:::

## Predict

```zig
const x = try graph.number(3);
var y = x;
for (0..4) |_| y = try graph.add(y, y);
graph.backward(y);
```

::: quiz What are the value of `y` and the slope of `x`?
- [ ] 12 and 4
- [ ] 48 and 4
- [x] 48 and 16
- [ ] 3 and 1

It's a road where each layer adds as much as came in. So everything doubles four times, forwards and backwards. That's how slopes explode.
:::

## Fix it

```zig
const more = try graph.tanh(try deep.through(graph, x, i));
x = if (deep.road) try graph.add(more, more) else more;
```

```text
error: 'deep.test.layers whose weights are all 0 change nothing, if there's a road' failed:
       slices differ. first difference occurs at index 0 (0x0)
```

::: quiz What's wrong?
- [ ] The `else` is missing something
- [x] It adds the layer to itself. The input has to go past it: `graph.add(x, more)`
- [ ] It should be `times` instead of `add`
- [ ] tanh has to come after the plus

This way there's no road at all, only a plain layer that's twice as loud.
:::

## Build it

### Exercise

Build the step: the deep network with its road, the size of the slopes, and the spirals.

Then bring the whole stage together. Build a block as it's used in large networks: `x + dropout(f(level(x)))`. Take 40 of them, small batches, and Adam. Make each of the parts optional, so that you can leave out one at a time.

Tests first: with weights of 0, forty blocks change nothing. The slopes agree with measured ones. And when the network is used, it gives the same answer twice. Then make a table with five seeds: everything on, and then without the road, without levelling, without dropout, and with plain steps instead of Adam. Report the loss on what it learned and on 1000 other points. Which part can you do without, and which one not?

```sh
zig build test --summary all
```

## Stretch

Take your trained network with 40 blocks and remove a single one, somewhere in the middle. How much worse does it get? Then swap two neighbours. Do the same with a plain network with 10 layers. With a road, you could say, a network isn't a chain but a crowd: each block adds its part to the same sum, and none is indispensable. Which block matters most? And how many can you take out before it no longer knows the spirals?
