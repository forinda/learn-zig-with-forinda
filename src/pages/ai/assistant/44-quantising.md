---
title: "Quantising to 4 bits"
description: "A weight is eight bytes and uses very few of them. Store each as one of sixteen levels, with a scale for every short block, and the file gets 12.8 times smaller — here is exactly what that costs."
group: "Assistant"
order: 4
step: 44-quantising
---

# Quantising to 4 bits

The model is 509,888 weights, each an f64. That is 4,079,104 bytes, and almost none of that precision is doing any
work: a weight of `0.41378926...` matters as *about 0.41*, and the digits after that are noise the training
happened to leave behind.

Four bits hold sixteen values. If a weight could be one of sixteen levels, the file would be sixteen times smaller.
The whole step is finding out what that costs, and the answer is neither "nothing" nor "everything".

## Why sixteen levels need a scale

Sixteen levels spread over every weight in the model would be useless. One large weight sets the spacing, and every
small weight — which is most of them — rounds to the same place, usually zero.

So the weights are cut into short **blocks**, and each block gets its own scale: the largest size in that block,
divided by the largest level. Within a block the weights are a similar size, so sixteen levels across that narrow
range are far finer than sixteen across the model.

<play-sixteenlevels />

Drag the block down and watch the small weights stop collapsing onto each other. That is the entire trick.

## What it costs to store

Half a byte for the code, plus the block's share of one f32 scale:

```text
  block   bytes a weight   smaller than f64
      8           1.000              8.0x
     16           0.750             10.7x
     32           0.625             12.8x
    128           0.531             15.1x
   1024           0.504             15.9x
```

The codes alone are a sixteenth of an f64. Everything above that is scales, and a longer block spreads one scale
over more weights. You can't get past 16×, and past about 64 you are paying in accuracy for very little.

::: tip A test that would have passed for the wrong reason
The scale is an f32, so a block's largest weight comes back within about seven digits, not exactly. The first
version of the round-trip test asserted it came back *exactly* and failed at `-0.8000000044703484`. The test was
wrong: it was asserting something the design never promised. It now asserts what is true, and asserts the
difference is there.
:::

## What it costs the model

Squash every weight to the nearest of its block's sixteen levels, then measure the loss on held-back text. The
model is 2.6246 as trained:

<play-smallerworse />

| block | bytes | smaller | loss | risen by |
|---|---|---|---|---|
| 8 | 509,888 | 8.0× | 2.7982 | 0.1736 |
| 16 | 382,416 | 10.7× | 2.8598 | 0.2352 |
| **32** | **318,680** | **12.8×** | **2.9107** | **0.2861** |
| 64 | 286,812 | 14.2× | 2.9792 | 0.3545 |
| 128 | 270,900 | 15.1× | 3.0090 | 0.3844 |
| 1024 | 257,232 | 15.9× | 3.1782 | 0.5536 |

Both columns rise together, which is the trade in one picture: fewer scales, smaller file, coarser rounding, worse
model. And the floor is not zero — even a block of 8, which saves nothing but the four bits themselves, costs
0.1736 nats a piece. Four bits is simply not enough to hold what the model knows, however carefully you scale them.

## Which parts mind

Squash one part at a time, at a block of 32:

| squashed | weights | risen by |
|---|---|---|
| the embedding | 131,072 | 0.0354 |
| every block | 247,744 | 0.1981 |
| the unembedding | 131,072 | 0.0493 |
| all of it | 509,888 | 0.2861 |

Per weight, the blocks are about three times as sensitive as the embedding. That makes sense: the embedding is a
lookup table where a small shift moves a word slightly, while the blocks are matrices whose products run through
five layers, and a rounding error at the bottom has four more layers to grow in.

The other number worth reading is the sum. The three parts cost **0.2828** between them, and squashing everything
at once costs **0.2861** — almost exactly the same. The damage is additive, so there is no clever part to protect:
what the model knows is spread across all of it.

## Can you still use it?

The loss says worse. The thing to do is look. The same opening, continued by both models:

```text
f64, 4,079,104 bytes
  Once upon a time there was a big, red car. The turtle was very beautiful. The string
  would grow and the stream belongled to a woman.

four bits, 318,680 bytes
  Once upon a time there was a sweet boy who was sick. He wanted to make a promise for
  anything. He asked for food for many memmerles and things all he was.
```

Both are recognisably this model: sentences that start well and lose the thread, which is what 2.6 nats a piece
looks like. The four-bit one breaks more words — `memmerles`, and elsewhere `oaszy patterplor` — because a rounded
unembedding sometimes puts a neighbouring piece first.

So: **12.8× smaller, still working, visibly rougher.** That is a real trade someone might take, which is more than
could be said for [the preference training](/ai/assistant/43-preferences) in the last step.

::: warning This is not how a 4-bit model is really run
Here the weights are squashed to the sixteen levels and then kept as f64, so the model runs unchanged and the loss
is the only thing measured. A real 4-bit runtime stores the codes packed two to a byte — `pack` and `unpack` do
that, and a test checks nine codes survive the round trip — and unpacks them during the multiply, which is where
the speed comes from. Measuring the loss is the honest half; the fast multiply is its own problem.
:::

## In the project

```sh
zig build run -Doptimize=ReleaseFast -- levels      # what four bits would save, arithmetic only
zig build run -Doptimize=ReleaseFast -- squash 60   # the loss at every block size
zig build run -Doptimize=ReleaseFast -- parts       # which parts mind
zig build run -Doptimize=ReleaseFast -- shrunk      # the same text, both models
```

::: code-group
<<< @/code/projects/ai/steps/44-quantising/src/quant.zig [quant.zig]
<<< @/code/projects/ai/steps/44-quantising/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/assistant/44-quantising) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
