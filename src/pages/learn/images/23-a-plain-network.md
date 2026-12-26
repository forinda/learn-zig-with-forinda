---
title: "A plain network"
description: "Check your understanding of a network that reads digits: how many weights it has, what they look for, and what its percentages are worth."
group: "Images"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 23-a-plain-network
competency: "I can train a network on tens of thousands of pictures, keep it in a file, and say what its result is worth"
---

# A plain network

**Read first:** [A plain network](/ai/images/23-a-plain-network) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz How many weights does 784 → 32 → 10 have, with the biases?
- [ ] 826
- [ ] 25,408
- [x] 25,450
- [ ] 250,880

784 × 32 + 32 are 25,120. And 32 × 10 + 10 are 330.
:::

::: quiz Why are the pixels divided by 255?
- [ ] So that they need less memory
- [x] So that the sums stay in the range where tanh isn't flat
- [ ] So that they add up to 1
- [ ] Because the files say so

With inputs up to 255, nearly every neuron would sit at −1 or 1, where there's no slope to learn from.
:::

::: quiz From round 5 to 14, what it learned goes up to 99.8%, and others stay at about 97.5%. What does it learn in these rounds?
- [ ] To read better
- [x] The pictures it already knows, by heart
- [ ] Nothing, the weights don't change any more
- [ ] It forgets

The gap between the two is what overfitting looks like.
:::

::: quiz You show the network a photo of a cat, 28 × 28 pixels. What do its ten probabilities add up to?
- [ ] About 0
- [ ] Less than 1, since it's none of them
- [x] 1
- [ ] That can't be calculated

Softmax always gives 1. It can only say which digit is the least unlikely, not that it isn't one.
:::

## Predict

```zig
const order = try inOrder(arena, 1000);
_ = try round(&scratch, net, &optimizer, pictures, order, 64, random);
```

::: quiz How many steps does the optimizer take, and how many pictures does it learn from?
- [ ] 1,000 steps, 1,000 pictures
- [ ] 16 steps, 1,000 pictures
- [x] 15 steps, 960 pictures
- [ ] 64 steps, 1,000 pictures

1,000 / 64 is 15, rounded down. The last 40 pictures don't fill a batch, so this round leaves them out. In the next one, they're others.
:::

## Fix it

```zig
for (which, answers, 0..) |i, *answer, row| {
    answer.* = pictures.answers[row];
```

```text
error: 'training.test.a network learns to tell two kinds of pictures apart' failed:
       try std.testing.expect(after < before / 5);
```

::: quiz The loss doesn't go down. What's wrong?
- [ ] The rate is too high
- [ ] There are too few neurons
- [x] The answers belong to other pictures: it has to be `pictures.answers[i]`
- [ ] The batch is too small

The pictures are shuffled, but the answers aren't. That's one of the most common mistakes of all, and no error message tells you. The loss does.
:::

## Build it

### Exercise

Build the step: batches of pictures, a round, the judge, and the file for the weights.

Then find the best plain network that you can. You may change the number of neurons, the layers, the rate, [dropout](/ai/deeper-networks/20-dropout-and-normalising) and the number of rounds. But keep to the rules: take the last 10,000 of the 60,000 for choosing, and use the 10,000 others only once, at the very end.

Tests first: the pictures for choosing never get into a batch. And a network that's kept and restored gives the same answers. Write down each try in a table, with its number of weights. How much better than 97.71% do you get? And how large is the difference between two runs with the same settings and different seeds?

If you'd like more: the network always answers, even if it's shown nonsense. Teach it to say "I don't know": if the highest probability is below some limit, it doesn't answer. Draw a line for all limits from 0 to 1: how many of the 10,000 does it still answer, and how many of these are right? Where would you put the limit for sorting letters, if a person can look at the rest?

```sh
zig build test --summary all
```
