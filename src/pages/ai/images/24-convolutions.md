---
title: "Convolutions"
description: "Small filters slide over the whole picture and look for the same thing everywhere. With an eighth of the weights, a network reads digits better, and it copes when they aren't in the middle."
group: "Images"
order: 3
step: 24-convolutions
---

# Convolutions

The [plain network](/ai/images/23-a-plain-network) gets 97.5% of all digits right. Now move every digit two pixels to the right. You'd hardly notice. The network drops to 77%.

No wonder. It has a weight of its own for each pixel. A neuron that has learned to look for a stroke at place 300 knows nothing about the same stroke at place 302. It would have to learn everything again for each place. That's a waste of weights, and of examples.

## One small filter for all places

In [Edges](/maths/image-processing/42-edges), you found the outlines in a photo with nine weights. You moved them over the picture, and at each place you multiplied them with the nine pixels below and added everything up:

<play-slide />

The nine weights are called a **filter** (or kernel), and the sliding is called a **convolution**. The result is a picture again. It shows not how dark it is, but **where** something was found, in this case a left edge.

What's below 0 becomes 0. You know that bend as relu. "Here's the opposite of a left edge" isn't something that the filter should report.

So far, you chose the weights yourself. But look: it's nothing but multiplying and adding. So a slope can go back through it, to each of the nine weights. **The network can find its filters by itself.** You only say how many there should be.

## Eighty weights

Take eight filters. Each one has nine weights and a bias, so 80 numbers together. The plain network has 100,480 in its first layer.

A filter uses its ten numbers at all 26 × 26 places. Why 26 and not 28? A box of 3 × 3 has to fit in completely, and so there's a pixel missing on each side.

For the slopes, this has a simple consequence. In [Autograd](/ai/deeper-networks/18-autograd#used-twice), a number that was used twice got both slopes, added up. A filter's weight is used 676 times in each picture. So it gets 676 slopes, all added up. It learns from every place at once.

## Only the largest of four

Does it matter exactly where an edge is? For reading a digit, hardly. So of every 2 × 2 numbers, we keep only the largest one:

<play-pool />

That's called **pooling**. It answers the question "is there a left edge somewhere around here?" 26 × 26 becomes 13 × 13. There's only a quarter of the numbers left, and a small move changes less.

It has no weights, so there's nothing to learn. On the way back, only the largest of the four gets the slope. The others had no influence on the result.

## The whole network

| Layer | Numbers | Weights |
|---|---|---|
| Picture | 28 × 28 | |
| 8 filters, relu | 8 × 26 × 26 | 8 · 10 = 80 |
| Pooling | 8 × 13 × 13 = 1,352 | 0 |
| Ten answers | 10 | 1,352 · 10 + 10 = 13,530 |

Together, that's 13,610. The plain network has 101,770. Both learned for five rounds, with the same rate:

```text
13610 weights
 round     loss   what it learned   others
     1   0.2428            97.14%   97.08%
     2   0.0889            97.93%   97.56%
     3   0.0699            98.35%   97.77%
     4   0.0594            98.26%   97.64%
     5   0.0525            98.72%   97.99%

101770 weights
 round     loss   what it learned   others
     1   0.2704            96.06%   95.73%
     2   0.1246            97.85%   97.02%
     3   0.0828            98.35%   97.11%
     4   0.0603            98.91%   97.53%
     5   0.0455            98.89%   97.52%
```

With about an eighth of the weights, it's a bit better on new digits: 201 mistakes instead of 248. That's a fifth fewer. And the gap between what it learned and others is smaller. Fewer weights can't learn as much by heart.

Fewer weights don't mean less work, by the way. Each one is used hundreds of times. A round takes 8 seconds here instead of 5.5.

## And if the digits move?

Neither network has ever seen a digit that wasn't in the middle:

```text
all digits moved to the right
pixels   filters     plain
     0     97.2%     96.6%
     1     96.3%     94.9%
     2     92.0%     77.3%
     3     82.1%     52.6%
     4     63.9%     33.9%
```

<play-shift />

With two pixels, there's a world between them. But at four, the one with filters is wrong for one digit in three as well. Why? The filters find their edges anywhere. But after them comes a layer of the plain kind, with a weight for each of the 1,352 places. It still knows where things are supposed to be.

So filters aren't magic. For more, you need more of them, one layer on top of the other: filters that look at what other filters have found. With each pooling, a place stands for a larger part of the picture, until in the end only one question is left: is it there, anywhere? That's what the next step does, with photos.

::: tip Try it
In the first figure, choose the 7 and the filter for a slanted line. Where does it find the most? Then try the 1. Could you tell the two apart, if you only got to see the picture on the right?
:::

## In the project

A row of numbers doesn't say how it forms a picture, so there's a `Shape` now:

<<< @/code/projects/ai/steps/24-convolutions/src/graph.zig#shape

`slide` is a new operation in the graph. Each row of `filters` is a filter. It has nine weights for **each layer** of the picture, since a second round of filters gets eight pictures at once:

<<< @/code/projects/ai/steps/24-convolutions/src/graph.zig#slide

You'd expect a loop over all places, with nine products inside. But it's faster the other way round. Take one weight, and multiply it with the whole picture. All these numbers lie side by side in memory, and the processor can take several at once:

<<< @/code/projects/ai/steps/24-convolutions/src/graph.zig#pairs

On the way back, the same pairs come up. Each weight collects from all places:

<<< @/code/projects/ai/steps/24-convolutions/src/graph.zig#slide-back

And pooling. `largest` finds the same place forwards and backwards:

<<< @/code/projects/ai/steps/24-convolutions/src/graph.zig#pool

With these two, the network is short:

<<< @/code/projects/ai/steps/24-convolutions/src/filters.zig#filters

It has `params` and `forward`, so `training.zig` can train it without a single change.

```sh
zig build run -Doptimize=ReleaseFast            # trains both networks, a bit over a minute, and moves the digits
zig build run -Doptimize=ReleaseFast -- slide   # a filter slides over a digit
zig build run -Doptimize=ReleaseFast -- pool    # a digit moves, and what's left of that after pooling
zig build run -Doptimize=ReleaseFast -- shift   # a digit wanders, and both networks say what they see
```

You need the files of MNIST in the folder `data`, as in [Pictures of digits](/ai/images/22-pictures-of-digits#mnist).

The most important test is the one from before: all slopes are compared with measured ones, now for two layers of filters with pooling. And this one checks what it's all about. If the picture moves, what's found moves along:

<<< @/code/projects/ai/steps/24-convolutions/src/filters.zig#test

`filters.zig` is new in this step, and `graph.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/24-convolutions`.

::: code-group
<<< @/code/projects/ai/steps/24-convolutions/src/filters.zig [filters.zig]
<<< @/code/projects/ai/steps/24-convolutions/src/graph.zig [graph.zig]
<<< @/code/projects/ai/steps/24-convolutions/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/images/24-convolutions) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
