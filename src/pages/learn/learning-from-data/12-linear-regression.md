---
title: "Linear regression"
description: "Check your understanding of the exact answer, points that pull, narrow valleys, and scaling the inputs."
group: "Learning from data"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 12-linear-regression
competency: "I can fit a line or a plane to data, exactly and by walking downhill, and say why inputs get scaled"
---

# Linear regression

**Read first:** [Linear regression](/ai/learning-from-data/12-linear-regression) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz How do you get the exact answer?
- [ ] With a very small rate
- [x] You set all slopes of the loss to 0, and solve the equations
- [ ] You draw the line through the first and the last point
- [ ] You try all weights

The loss is a bowl with one lowest place, and there the slope is 0 in every direction.
:::

::: quiz An input goes from 0 to 5000, another from 0 to 1. You walk downhill without scaling. What happens?
- [ ] It doesn't matter
- [ ] The weight of the small input flies away
- [x] The rate has to be tiny because of the large input, and the weight of the small one hardly moves
- [ ] The loss gets negative

The loss bends sharply for the large input, and that decides about the rate. For the small one it's far too low.
:::

::: quiz You've scaled 40 rides, and learned from them. Now you want to predict a new one. How do you scale it?
- [ ] With its own mean and deviation
- [x] With the mean and the deviation of the 40 rides
- [ ] Not at all
- [ ] You learn all over again with 41

The weights belong to that scale. A new ride has to be measured with the same ruler.
:::

::: quiz The model is off by 10 minutes on average, and the times go up and down by 10 minutes by chance. What can you do?
- [ ] More steps
- [ ] A smaller rate
- [x] Nothing with these inputs: chance can't be predicted
- [ ] Round the answers

Only a new input that explains part of the chance would help, for example the wind.
:::

## Predict

```zig
const xs = [_][1]f64{ .{0}, .{1}, .{2} };
const ys = [_]f64{ 5, 5, 5 };
const model = Model(1).exact(&xs, &ys).?;
```

::: quiz What are the weight and the bias?
- [ ] 5 and 0
- [x] 0 and 5
- [ ] 1 and 5
- [ ] `null`, so it crashes

All points are 5 high. The best line is level, and the loss is 0.
:::

## Fix it

The elimination takes multiples of one row away from the others:

```zig
const times = a[row][i] / a[i][i];
for (&a[row], a[i]) |*number, above| number.* -= times * above;
```

```text
error: 'regression.test.equations worked out on paper' failed:
       actual 1.6428571428571428, not within absolute tolerance 0.000000000001 of expected 1.5
```

::: quiz What's missing?
- [ ] The rows have to be swapped
- [x] The right side: `b[row] -= times * b[i]`
- [ ] The division by the diagonal
- [ ] `times` has to be negative

What you do to an equation, you do to both sides. 1.6428… is 23 / 14: the first equation, as if the second one didn't exist.
:::

## Build it

### Exercise

Build the step: the model, `solve`, the exact answer, the walk, and scaling.

Then make the model bend without changing a line of it. Give it $x$ **and** $x^2$ as two inputs. Then it learns $w_1 x + w_2 x^2 + b$, and that's a parabola. For the model, it's just another column.

Tests first: from the points of $y = x^2 - 3x + 1$, it finds 1, −3 and 1. Then take air drag. A rider needs 60, 105, 180, 290 and 450 watts at 20, 25, 30, 35 and 40 km/h. Does it fit better with $x$, with $x^2$, or with $x^3$? Which one would you expect from physics? And what does your best model say for 60 km/h, would you trust it?

If you'd like more: squares make the line run after every wrong number. Take the distance itself instead, without squaring. There are no equations for that, but you can walk: the slope of a distance is 1 or −1. Compare both on 20 good points and one that's 100 too high. Which line would you rather have? And what does the walk do at the end, when it's nearly there? Networks often use a mixture of both, called the Huber loss. Can you see what it's good for?

```sh
zig build test --summary all
```
