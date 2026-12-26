---
title: "Train, validate, test"
description: "Check your understanding of the three parts, choosing between models, taking turns, and leaks."
group: "Learning from data"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 14-train-validate-test
competency: "I can split data into parts to learn, to choose and to report, and find what leaks from one to another"
---

# Train, validate, test

**Read first:** [Train, validate, test](/ai/learning-from-data/14-train-validate-test) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz A model with one nearest neighbour is right on 100% of the rows it learned from. What does that tell you?
- [ ] It's the best model
- [x] Nothing: the closest row to each of them is the row itself
- [ ] There's a leak
- [ ] There are too few rows

It would even reach 100% if the answers were tossed with a coin.
:::

::: quiz You tried 20 models on the second part, and the best one has 93%. What do you report?
- [ ] 93%
- [ ] The mean of all 20
- [x] The result of that one model on the third part
- [ ] 93%, but with an interval

The best of 20 is also the luckiest. Only rows that had no say in the choice give a fair number.
:::

::: quiz The third part says 85%, and you're disappointed. You change the model until it says 90%. What's 90% now?
- [ ] An honest result
- [x] A result on a part to choose with. There's no third part any more
- [ ] A leak from the first part
- [ ] A mistake in the program

As soon as you decide something by it, it has a say in the choice. You'd need new rows.
:::

::: quiz You want to tell photos of dogs from photos of cats, and you've got ten photos of each animal. How do you deal them out?
- [ ] Shuffle all photos, then cut
- [ ] The first photos of each animal to learn, the last ones to report
- [x] Shuffle the animals, so that all photos of one animal are in the same part
- [ ] All dogs in one part, all cats in the other

Otherwise the model recognises Rex, not dogs.
:::

## Predict

```zig
var order: [10]usize = undefined;
const parts = split(random, &order);
```

::: quiz How many rows are in `parts.learn`, `parts.choose` and `parts.report`?
- [ ] 10, 10 and 10
- [x] 6, 2 and 2
- [ ] 6, 8 and 10
- [ ] It depends on chance

The cuts are at 10 × 6 / 10 and 10 × 8 / 10. Only which rows they are depends on chance.
:::

## Fix it

```zig
return .{ .learn = order[0..a], .choose = order[a..b], .report = order[a..] };
```

```text
error: 'split.test.every row is in exactly one part' failed:
       expected 1, found 2
```

::: quiz What's wrong?
- [x] The last part begins at `a` instead of `b`, so it has all the rows of the second part in it
- [ ] The rows aren't shuffled
- [ ] Some rows are missing
- [ ] `order` is too short

Nothing would crash, and the result would look plausible. It would only be too good, because those rows helped to choose.
:::

## Build it

### Exercise

Build the step: shuffling and cutting, the neighbours, and taking turns.

Then build a guard. Write `leaks(rows, a, b)`, which counts how many rows of part `b` are also in part `a`, with the same numbers in all inputs. Tests first: 0 for the moons, and for the table with every row twice, more than a third of the last part.

Next, repeat the choice from the page 200 times, each time with new moons. How often does each number of neighbours win? And how much higher is the winner's result on the second part than on the third, on average? That difference is the price of choosing.

If you'd like more: give the neighbours a third input that's pure chance, and then a tenth and a fiftieth. What happens to the share of right answers? In many dimensions, everything is about equally far from everything else, and "close" loses its meaning. It's called the curse of dimensionality. So how can a network tell pictures apart that have thousands of pixels? Think of [24 words](/ai/maths-for-ai/06-eigenvectors-and-pca#24-words) and their two directions: are all those dimensions really used?

```sh
zig build test --summary all
```
