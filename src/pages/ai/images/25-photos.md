---
title: "Photos"
description: "Colour photos of ten kinds of things, a deeper network with filters and roads past them, new pictures made out of old ones, and eight helpers that do the work at the same time."
group: "Images"
order: 4
step: 25-photos
---

# Photos

Digits are easy. They're all black on white, in the middle, and as large as each other. Real photos are nothing like that. A dog may be brown, white or black. It stands in a meadow, lies on a sofa, or only looks into the picture from below. That's what you'll take on now.

## Ten kinds of things

The photos come from **CIFAR-10**: 60,000 of them, tiny ones with 32 × 32 pixels. Each shows one of ten things: plane, car, bird, cat, deer, dog, frog, horse, ship or truck. There are 50,000 to learn from, and 10,000 others.

At this size, people get about 94% right. The frog is often nothing but a green blob.

A colour pixel has three numbers, for red, green and blue. You know that from [What a colour is](/maths/colour/23-what-a-colour-is). So a photo is three pictures on top of each other:

<play-channels />

(The pictures in the figures are painted by a small program. You'll see the photos in your terminal.)

For a filter, that changes little. It now has nine weights for **each layer**, so 27 and a bias. That way, it can look for "green in the middle, brown to the left of it".

## The plain network fails

Let's see first how far the network for digits gets. It has 3,072 inputs now, and so 394,634 weights:

```text
./zig-out/bin/ai  2623.73s user 33.21s system 390% cpu 11:19.91 total
learned   others
     1    1.866             39.5%    37.2%
     2    1.702             43.0%    41.9%
     3    1.626             45.2%    44.4%
     4    1.573             45.7%    44.3%
     5    1.529             47.5%    45.0%
```

45% is a lot better than guessing, which would be 10%. But more than half are wrong. And it doesn't even get what it learned from right, so more photos wouldn't help much. It's the wrong kind of network.

## Deeper

In [Convolutions](/ai/images/24-convolutions#and-if-the-digits-move), eight filters found edges. A cat isn't an edge. But edges together make an ear, and two ears, eyes and whiskers together make a cat. So put filters on top of filters. The second layer doesn't look at the photo, but at what the first one found.

Here's how much of the picture a number can see, from layer to layer:

<play-reach />

In the first layer, it's 3 × 3 pixels, just enough for an edge. After the first stage, it's 12 × 12. After the second one, a number in the middle already sees the whole photo.

There are three stages, and all of them are built alike:

1. a layer of filters, and relu
2. pooling: half as high and half as wide
3. two more layers of filters, with a [road](/ai/deeper-networks/21-residual-connections) past them: $\text{out} = x + f(x)$

| Stage | Result | Filters |
|---|---|---|
| 1 | 16 × 16 | 8 |
| 2 | 8 × 8 | 16 |
| 3 | 4 × 4 | 32 |

With each stage, there are fewer places and more filters. So the network knows less and less about **where** something is, and more and more about **what** it is. At the end, ten scores are calculated from 32 · 4 · 4 = 512 numbers.

Every filter may stick out over the edge by a pixel here, and there it finds zeros. That keeps the size, and it has to: you can only add $x$ and $f(x)$ if both are equally large.

All of that takes 35,466 weights, less than a tenth of the plain network.

## More photos for free

50,000 photos aren't many. But you can make more. A cat that looks to the left is still a cat when it looks to the right:

<play-vary />

Turned over or not, and moved by up to three pixels each way: that's 2 · 7 · 7 = 98 pictures from each photo. The network practically never gets the same one twice, so it can hardly learn them by heart. That's called **augmentation**.

It has to fit the data, though. For digits, turning over would be wrong: a 2 in a mirror isn't a 2. And photos of the test stay as they are.

## The results

```text
sight.net: 35466 weights, 8 helpers
 round     loss   what it learned   others
     1    1.529             57.8%    56.5%
     2    1.214             62.4%    61.2%
     3    1.102             67.2%    64.1%
     4    1.027             69.0%    66.0%
     5    0.971             71.6%    68.3%
     6    0.927             71.0%    68.1%
     7    0.887             73.6%    69.5%
     8    0.854             73.8%    69.7%
     9    0.824             75.2%    70.8%
    10    0.793             75.1%    72.3%
```

72.3% instead of 45.0%, with less than a tenth of the weights. (Up to round 9, only 2,000 photos are counted for each column, to save time. The last line counts 10,000.)

And were the varied photos worth it? Here's the last round of the same network without them:

| | what it learned | others |
|---|---|---|
| always the same photos | 84.8% | 70.0% |
| varied photos | 75.1% | 72.3% |

Without them, it looks much better, but only on the photos that it knows. It has begun to learn them by heart. With them, learning is harder, and what it learns counts for others too.

::: tip Try it
In the last figure, turn the plane over. Would you still call it a plane? Now think of a photo of a street sign with words on it. What would go wrong there?
:::

## In the project

A photo in the file is one byte for the answer, and then the three colours, one after another. To the rest of the program, that's simply a picture with 96 rows. So `training.zig` works as before:

<<< @/code/projects/ai/steps/25-photos/src/photos.zig#read

<<< @/code/projects/ai/steps/25-photos/src/photos.zig#varied

The network, with its three stages:

<<< @/code/projects/ai/steps/25-photos/src/sight.zig#sight

### Eight helpers

All these filters mean work: 1.7 million multiplications for each photo, and about twice as many on the way back. Times 50,000, times ten. On a single core, that takes about 20 minutes. But your computer has several cores, and the photos of a batch have nothing to do with each other. So deal them out:

<<< @/code/projects/ai/steps/25-photos/src/crew.zig#crew

You know threads from [Many clients](/guide/networking/57-many-clients). What matters here is what they share. They all **read** the same weights, and nobody changes them meanwhile. But each one **writes** its slopes into a place of its own. Only when all have finished are the slopes added up. So nobody has to wait for anyone, and there's no lock.

The average of eight averages is the average of all. That's why the result is the same as with one thread, and a test checks it:

<<< @/code/projects/ai/steps/25-photos/src/crew.zig#test

### Smaller and smaller steps

At the beginning, large steps are good. At the end, they make the network jump around the lowest point. So the rate goes down from round to round, from 0.003 to a tenth of that:

<<< @/code/projects/ai/steps/25-photos/src/main.zig#study

You need the photos (170 MB):

```sh
mkdir data
cd data
curl -O https://www.cs.toronto.edu/~kriz/cifar-10-binary.tar.gz
tar xzf cifar-10-binary.tar.gz
cd ..
```

```sh
zig build run -Doptimize=ReleaseFast              # trains both networks, about ten minutes
zig build run -Doptimize=ReleaseFast -- colours   # red, green and blue of a photo
zig build run -Doptimize=ReleaseFast -- vary      # a photo, turned over and moved
zig build run -Doptimize=ReleaseFast -- reach     # what a place in each stage sees
zig build run -Doptimize=ReleaseFast -- learn     # a new network learns, and says what it sees
```

Your terminal needs 24-bit colours for them, as in [Terminal colours](/maths/terminal/47-terminal-colours).

`photos.zig`, `sight.zig` and `crew.zig` are new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/25-photos`.

::: code-group
<<< @/code/projects/ai/steps/25-photos/src/photos.zig [photos.zig]
<<< @/code/projects/ai/steps/25-photos/src/sight.zig [sight.zig]
<<< @/code/projects/ai/steps/25-photos/src/crew.zig [crew.zig]
<<< @/code/projects/ai/steps/25-photos/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/images/25-photos) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
