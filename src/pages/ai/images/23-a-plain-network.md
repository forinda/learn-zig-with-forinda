---
title: "A plain network"
description: "A network with 101,770 weights learns to read handwritten digits: 97.7% of pictures it has never seen. Draw your own digits for it, look at what its weights look for, and keep it in a file."
group: "Images"
order: 2
step: 23-a-plain-network
---

# A plain network

You have everything you need: pictures as rows of 784 numbers, a [graph](/ai/deeper-networks/18-autograd) that finds the slopes, and [batches with Adam](/ai/deeper-networks/19-batches-and-adam). Now put them together. There's nothing new to invent, and that's the point. The network from two spirals reads handwriting too, if you give it more inputs.

Try it before you build it. This one is already trained:

<play-scribble />

## The network

$$
784 \;\to\; 128 \;\to\; 10
$$

There are 784 inputs, a pixel each. Then a hidden layer with 128 neurons and tanh, and ten scores, one for each digit. [Softmax](/projects/neural-network/05-probability) makes probabilities out of them, and the loss is $-\ln p$ of the right one.

How many weights is that? Every neuron has one for each input, and a bias:

$$
(784 \cdot 128 + 128) + (128 \cdot 10 + 10) = 101{,}770
$$

Before the pixels go in, they're divided by 255. Then they're between 0 and 1. With numbers up to 255, the sums would be so large that tanh would be flat everywhere, and you know from [Dropout and normalising](/ai/deeper-networks/20-dropout-and-normalising#what-happens-to-the-numbers-in-between) what comes of that.

## What a weight looks for

To see what happens in there, take the hidden layer out for a moment. Then each answer has exactly one weight for each pixel. So the weights are a picture too:

<play-weigh />

The score is the sum of the picture on the right. It's a [dot product](/maths/vectors/09-dot-product): large if ink is where the weights are orange, small if it's where they're blue. Nobody told the network that a 0 has a hole in the middle. But ink in the middle speaks strongly against a 0.

In the last step, you compared with averages. This is better. An average only knows what a 3 looks like. The weights know what **makes a 3 different** from the other nine.

But it's still just a single stencil for each digit. A 7 with a line through it and one without have to share theirs. With a hidden layer, there are 128 stencils, and each digit can put its own mix together from them.

## The results

```text
{ 784, 10 }: 7850 weights
 round     loss   what it learned   others
     1   0.4401            91.78%   91.83%
     2   0.2965            92.51%   92.24%
     3   0.2785            92.87%   92.34%
     4   0.2699            92.79%   92.39%
     5   0.2632            93.26%   92.65%

{ 784, 32, 10 }: 25450 weights
 round     loss   what it learned   others
     1   0.3545            94.22%   93.69%
     2   0.1886            95.98%   95.16%
     3   0.1480            96.54%   95.66%
     4   0.1254            97.18%   96.27%
     5   0.1082            97.27%   96.08%

{ 784, 128, 10 }: 101770 weights
 round     loss   what it learned   others
     1   0.2722            96.20%   95.73%
     2   0.1270            97.70%   96.91%
     3   0.0849            98.21%   97.06%
     4   0.0627            98.70%   97.32%
     5   0.0481            99.40%   97.71%
```

A **round** means that it has seen each of the 60,000 pictures once. The averages got 82.03%. A single layer gets 92.65%, and with 128 hidden neurons it's 97.71%. Of 10,000 digits that it has never seen, it gets 229 wrong.

What if it goes on learning?

<play-rounds />

With 128 neurons, what it learned gets close to 100%. But with others, it has hardly moved since round 5: always about 97.5%. More learning doesn't help any more. From there on, it only learns the 60,000 by heart. That's [overfitting](/ai/learning-from-data/15-overfitting) again, a mild kind.

## Is 97.71% good?

It sounds like a lot. But a postcode has five digits. If each one is right with 97.71%, then all five are right with $0.9771^5 = 0.89$. So one letter in nine would go to the wrong place.

And the network has a weakness that the percentages don't show. In MNIST, every digit is neatly in the middle. The field above moves yours there before the network gets it. Without that, it would be lost, since each weight belongs to a fixed pixel. We'll look at that in the next step, and put it right.

::: tip Try it
In the first figure, draw a 1 with a long flag and a foot, as many people in Europe write it. Then draw an X or a smiling face. It has to say something, since its ten probabilities always add up to 1. How sure is it?
:::

## In the project

The network itself is the one from [Autograd](/ai/deeper-networks/18-autograd), not a line has changed. What's new is `training.zig`: everything you need to train with many pictures. First, a batch. Only now do the bytes become `f64`, and only for the few pictures of the batch:

<<< @/code/projects/ai/steps/23-a-plain-network/src/training.zig#fill

Then a round. `net` is `anytype`: whatever has `params` and a `forward` can learn here. The next networks will too:

<<< @/code/projects/ai/steps/23-a-plain-network/src/training.zig#round

### Don't calculate what nobody needs

The graph used to find a slope for everything, for the pixels as well. But nobody wants to change the pixels. So an input can now come without slopes, and the graph leaves that part out. And if a pixel is 0, as four of five are, then its products are 0 too:

<<< @/code/projects/ai/steps/23-a-plain-network/src/graph.zig#dot-back

A round used to take 10.5 seconds. Now it takes 5.5, and a test makes sure that the slopes of the weights are the same as before.

### Keep what it learned

You don't want to train again every time. The weights are just numbers, so write them into a file, 4 bytes each. `restore` first checks that the size is right:

<<< @/code/projects/ai/steps/23-a-plain-network/src/training.zig#keep

You need the files from the [last step](/ai/images/22-pictures-of-digits#mnist) in the folder `data`, and `-Doptimize=ReleaseFast`. Without it, you'd wait very long:

```sh
zig build run -Doptimize=ReleaseFast             # trains three networks, in under a minute, and keeps them
zig build run -Doptimize=ReleaseFast -- train    # it learns, and says what it sees meanwhile
zig build run -Doptimize=ReleaseFast -- guess    # the trained one, with all its mistakes
zig build run -Doptimize=ReleaseFast -- looks    # weights as pictures, while they're learned
```

`guess` needs the network that the first one keeps.

<<< @/code/projects/ai/steps/23-a-plain-network/src/training.zig#test

`training.zig` is new in this step, and `graph.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/23-a-plain-network`.

::: code-group
<<< @/code/projects/ai/steps/23-a-plain-network/src/training.zig [training.zig]
<<< @/code/projects/ai/steps/23-a-plain-network/src/graph.zig [graph.zig]
<<< @/code/projects/ai/steps/23-a-plain-network/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/images/23-a-plain-network) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
