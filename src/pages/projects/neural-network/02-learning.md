---
title: "Learning"
description: "How wrong a model is as one number, derivatives worked out from scratch, the chain rule, gradient descent, checking a slope by measuring it, and why a large step makes learning explode."
group: "A neural network"
order: 2
step: 02-learning
---

# Learning

In the last step you chose the weights. Now the program finds them. The idea fits in one sentence: measure how wrong
the model is, work out which way to move each number to make it less wrong, move a little, and repeat.

The example is a line with one weight and one bias. A ride takes two minutes a kilometre, and one minute to get going,
but the program isn't told that. It only sees four rides:

```text
kilometres x    0   1   2   3
minutes y       1   3   5   7
```

## How wrong: the loss

The **loss** is one number for how wrong the model is. For each ride, take the difference between the model's answer
and the real one, square it, and average:

```text
loss = ((ŷ₁ - y₁)² + (ŷ₂ - y₂)² + … ) / n        ŷ = w × x + b
```

<<< @/code/projects/neuro/steps/02-learning/src/learn.zig#line

Squaring does two jobs. A mistake of -3 counts as much as one of 3, so mistakes can't cancel out. And a large mistake
counts for much more than a small one: twice as wrong is four times the loss.

Start with `w` = 0 and `b` = 0, and every answer is 0. The mistakes are -1, -3, -5 and -7, so the loss is
(1 + 9 + 25 + 49) / 4 = 21.

## The mathematics: slopes

The loss depends on `w` and `b`. Picture it as a landscape: `w` runs east, `b` runs north, and the loss is the height
of the ground. The best model is at the bottom of the valley. You're standing somewhere in fog, so you can't see the
bottom, but you can feel which way the ground slopes under your feet.

That slope is a **derivative**: how fast the result changes when one number changes. Measure it by moving a little,
a distance `h`, and dividing the change in height by the distance:

```text
slope of f at x  ≈  (f(x + h) - f(x)) / h
```

For `f(x) = x²` at `x` = 3, that gives 7 for `h` = 1, about 6.1 for 0.1, and about 6.01 for 0.01. It's settling on 6. Algebra
says why:

```text
((x + h)² - x²) / h  =  (x² + 2xh + h² - x²) / h  =  2x + h
```

As `h` shrinks to nothing, what's left is `2x`: at 3, exactly 6. That's the derivative of `x²`, and it works at every
`x`. These four rules cover everything in this step:

| Function | Its slope | Why |
|---|---|---|
| a number that doesn't depend on `x` | 0 | it doesn't change |
| `a × x` | `a` | each 1 added to `x` adds `a` |
| `x²` | `2x` | worked out above |
| a sum, `f + g` | slope of `f` + slope of `g` | the changes add up |

One more rule joins them. When `x` changes `u`, and `u` changes `y`, the effects multiply. This is the **chain rule**:

```text
slope of y for x  =  (slope of y for u) × (slope of u for x)
```

If a pedal turns the chainring once, and the chainring turns the wheel three times, the pedal turns the wheel three
times. Two gears multiply too.

### The loss's slopes

For one ride, call the mistake `m = w × x + b - y`. The loss is `m²`. Now use the chain rule, through `m`:

```text
slope of m² for m        = 2m
slope of m  for w        = x          (w × x changes by x; b and y don't change)
slope of m  for b        = 1

slope of the loss for w  = 2m × x
slope of the loss for b  = 2m
```

Over many rides, average them. At the start, by hand:

```text
for w:  2 × (-1×0 + -3×1 + -5×2 + -7×3) / 4  =  2 × (-34) / 4  =  -17
for b:  2 × (-1 + -3 + -5 + -7) / 4          =  2 × (-16) / 4  =  -8
```

<<< @/code/projects/neuro/steps/02-learning/src/learn.zig#slopes

Both are negative: raising `w` or `b` lowers the loss. All a model's slopes together are its **gradient**.

## Walking downhill

A slope points uphill, so go the other way. Each number moves by its slope times the **rate**, a small number that
sets how long a step is:

```text
w = w - rate × slope for w
b = b - rate × slope for b
```

<<< @/code/projects/neuro/steps/02-learning/src/learn.zig#step

This is **gradient descent**, and it's how every network in use today learns, with refinements. Running it:

```text
$ zig build run
slopes at the start: w -17.000, b -8.000
measured:            w -17.000, b -8.000

step   0: loss 21.0000, w 0.000, b 0.000
step   1: loss 7.0587, w 0.850, b 0.400
step   2: loss 2.3730, w 1.343, b 0.633
step   3: loss 0.7981, w 1.628, b 0.768
step  50: loss 0.0000, w 2.005, b 0.989
step 100: loss 0.0000, w 2.001, b 0.997
step 150: loss 0.0000, w 2.000, b 0.999
step 200: loss 0.0000, w 2.000, b 1.000
```

Two minutes a kilometre and one to get going: it found the rule from four examples. The steps get shorter by
themselves, because the ground gets flatter near the bottom.

## Check a slope by measuring it

A mistake in a slope formula is hard to see: the program runs, and learns badly. So check it against the definition.
Move each number a little both ways, and see what the loss does:

<<< @/code/projects/neuro/steps/02-learning/src/learn.zig#nudge

Moving both ways is much more accurate than one way: for `x²` the extra `h` cancels out, and the answer is exact apart
from rounding. This check works for any model, however large, and you'll use it again on the
[whole network](/projects/neural-network/06-backpropagation). It's too slow to learn with, because it computes the
loss twice for every number in the model.

## How long a step

The rate matters. Ten times the rate, 0.5, doesn't learn ten times as fast:

```text
$ zig build run -- 0.5
…
step   0: loss 21.0000, w 0.000, b 0.000
step   1: loss 215.3750, w 8.500, b 4.000
step   2: loss 2208.9688, w -18.750, b -8.750
step   3: loss 22656.0780, w 68.500, b 32.125
```

Each step jumps right over the valley and lands higher on the other side, where the slope is steeper, so the next jump
is longer. After a few dozen steps the numbers no longer fit in an `f32`: they become `inf`, then `nan`, "not a number".

For this loss the limit can be worked out: the ground curves most in one direction, by about 8.4, and learning
is stable for rates below 2 / 8.4 ≈ 0.238. At 0.23 it settles; at 0.24 it grows without end. For a real network nobody can work the limit out,
so people try a few rates. When a loss climbs or turns into `nan`, the rate is the first thing to lower.

Here is the same valley from above. Pick a rate and watch the path:

<play-descent />

::: tip Try it
Run it with a rate of 0.001. After 200 steps it's still far from the answer. Too small is safe, and slow.
:::

## In the project

`src/learn.zig` replaces the neuron: a line is a neuron with one input. `main` trains it, with the rate from the
command line:

<<< @/code/projects/neuro/steps/02-learning/src/main.zig#train

<<< @/code/projects/neuro/steps/02-learning/src/learn.zig#test

The project's files:

::: code-group
<<< @/code/projects/neuro/steps/02-learning/src/learn.zig [learn.zig]
<<< @/code/projects/neuro/steps/02-learning/src/main.zig [main.zig]
<<< @/code/projects/neuro/steps/02-learning/build.zig [build.zig]
<<< @/code/projects/neuro/steps/02-learning/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/neural-network/02-learning) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
