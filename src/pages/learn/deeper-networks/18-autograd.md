---
title: "Autograd"
description: "Check your understanding of the graph, the way back, numbers that are used twice, and what it all costs."
group: "Deeper networks"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 50
step: 18-autograd
competency: "I can build a graph that finds the slopes of any calculation, and check them against measured ones"
---

# Autograd

**Read first:** [Autograd](/ai/deeper-networks/18-autograd) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz A result `a × b` has the slope 5, with a = 2 and b = 3. What does it pass on?
- [ ] 10 to a, and 15 to b
- [x] 15 to a, and 10 to b
- [ ] 5 to both
- [ ] 2.5 to both

Each side gets the slope times the value of the other one: 5 × 3 and 5 × 2.
:::

::: quiz Why does the way back go through the list from the end?
- [ ] Because it's faster
- [x] So that all who use a result have added their share before it passes its slope on
- [ ] Because the weights are at the end
- [ ] The order doesn't matter

A result always comes after the numbers it was made from. So from the back, nobody is too early.
:::

::: quiz Why does training need more memory than using a network?
- [ ] The weights are larger
- [ ] The slopes need more digits
- [x] All results on the way have to be kept until the slopes come back
- [ ] It doesn't

`times` needs the value of the other side, and `tanh` needs its own result. When you only use the network, each layer can be forgotten as soon as the next one is done.
:::

::: quiz A network has a million weights and one loss. Why go backwards, and not carry the slopes along forwards?
- [ ] Forwards gives wrong slopes
- [x] Forwards, each number would need a slope for each weight. Backwards, one is enough
- [ ] Forwards doesn't work with tanh
- [ ] It makes no difference

With one input and a million results, it would be the other way round.
:::

## Predict

```zig
const x = try graph.number(4);
const y = try graph.times(x, x);
const z = try graph.add(y, y);
graph.backward(z);
```

::: quiz What are the value of `z` and the slope of `x`?
- [ ] 32 and 8
- [x] 32 and 16
- [ ] 16 and 8
- [ ] 32 and 4

z is 2x². y is used twice, so its slope is 2. x is used twice too, and each time it gets 2 × 4.
:::

## Fix it

```zig
x.slopes[k] = s * y.values[other];
y.slopes[other] += s * x.values[k];
```

```text
error: 'graph.test.a number that's used twice collects both slopes' failed:
       expected 7, found 6
```

::: quiz What's wrong?
- [ ] The second line has the wrong side
- [x] The first line sets the slope instead of adding to it, and so it forgets the direct path
- [ ] The slopes aren't set to 0 beforehand
- [ ] The test should expect 6

From the end, the direct path brings its 1 first. Then the square comes and overwrites it with 3, and adds 3. It has to be `+=`.
:::

## Build it

### Exercise

Build the step: the grid, the operations, the way back, and the network on top.

Then add two operations of your own, `exp` and `divide`. For $\frac{a}{b}$, the slopes are $\frac{s}{b}$ for $a$ and $-\frac{s \times a}{b^2}$ for $b$. Tests first: the slopes agree with measured ones. Then build a sigmoid out of nothing but small parts, $\frac{1}{1 + e^{-z}}$. Its slope should be $p \times (1 - p)$, and nobody has told the program that.

And one more thing: draw your graph. Write a function that prints a line for each node, with its operation, its size, and which nodes it came from. How many nodes does the network with three layers have? Does the number change if you give it more examples?

If you'd like more: large networks run out of memory because of all the results that have to be kept. Here's a trick: in a chain of 100 operations, only keep every tenth result. On the way back, when you need one of those in between, calculate the ten again from the last one you kept. How much more work is that, and how much memory does it save? Which distance is best for a chain of $n$? It's called checkpointing, and nearly every large model is trained with it.

```sh
zig build test --summary all
```
