---
title: "Residual connections"
description: "Why more layers can make a network worse, and how one plus sign repairs it: a road past each layer, along which both the numbers and the slopes get through."
group: "Deeper networks"
order: 4
step: 21-residual-connections
---

# Residual connections

A network with 40 layers can do everything that one with 5 can. The other 35 would only have to pass on what they get. So more layers should never do any harm.

But they do. Here's a network that has to tell two spirals apart, after 300 steps:

```text
loss after 300 steps
layers    plain     road
     1    0.133    0.209
     5    0.000    0.002
    10    0.001    0.001
    20    0.540    0.000
    40    0.659    0.000
```

Look at the column "plain". One layer is too few. With 5 and 10, it works. With 40, the loss is hardly better than a coin with 0.693. And this isn't [overfitting](/ai/learning-from-data/15-overfitting), since it's bad even on what it learned. It can't learn at all.

And the column "road"? It has just a single plus sign more in each layer.

## The slopes don't get through

A slope on its way back has to go through every layer, and each one multiplies it by something. You know what comes of that. If it's a bit less than 1 each time, then after many layers nothing is left: $0.8^{40} = 0.0001$. If it's a bit more, it explodes: $1.2^{40} = 1470$.

<play-vanish />

```text
how large the slopes are, before the first step
layers     at the last   in the middle   at the first
  5 plain    1.4e-3          1.1e-3         1.2e-3
  5 road     2.8e-3          4.0e-3         6.8e-3
 20 plain    1.7e-3          1.3e-3         3.7e-4
 20 road     1.5e-3          2.7e-3         1.1e-2
 50 plain    1.3e-3          3.0e-4         6.8e-5
 50 road     2.9e-3          9.7e-3         2.2e-1
```

With 50 plain layers, the first one only gets a twentieth of the slope that the last one has. This is the **vanishing gradient**, and you've already met it in small, in [Logistic regression](/ai/learning-from-data/13-logistic-regression#sure-and-wrong).

And the numbers on their way forward have the same trouble. Every layer squeezes them a bit. After enough of them, everything that goes in comes out the same:

<play-stack />

If the last layer can't tell two inputs apart any more, there's nothing left to learn from. The slopes are the smaller problem then.

## A road past the layer

The idea is from 2015, and it's surprisingly simple. A layer shouldn't replace what it gets. It should only **add** something to it:

$$
\text{out} = x + f(x)
$$

$f$ is the layer from before, with its weights and its bend. The $x$ goes past it on a road of its own. It's called a **residual connection**, because the layer only has to learn the rest, what's still missing.

What does that do to the slope? You know the rule for a plus: it passes the slope on [unchanged, to both sides](/ai/deeper-networks/18-autograd#each-operation-knows-its-own-little-part). So:

$$
\frac{\partial \, \text{out}}{\partial x} = 1 + f'(x)
$$

There's now a 1 in it. Even if $f'$ is tiny, the slope gets through. It has a road from the last layer to the first, and no layer on it can take anything away.

And doing nothing has become easy. For $f(x) = 0$, all weights just have to be 0. A plain layer would have to learn to copy its input exactly, right through a bend. So a layer that isn't needed doesn't get in the way.

<play-spiral />

## Is it always so?

I've repeated it with five other seeds:

- With 10 layers, both work. The road makes hardly any difference.
- With 20 plain layers, it's a matter of luck. Two of five had a loss above 0.3, one reached 0.001.
- With 40 plain layers, all five got stuck between 0.62 and 0.69. With the road, all five were at 0.000.

So you don't need it for small networks. The deeper you go, the less you can do without.

The road has a price too. Look at the last row of the table above. With 50 layers, the slope **grows** on its way back, to nearly eighty times as much. Each layer adds something, and that adds up. So in deep networks, the road always comes together with [normalising](/ai/deeper-networks/20-dropout-and-normalising#keeping-the-numbers-in-range): first level the numbers, then the layer, then add.

$$
\text{out} = x + f(\text{level}(x))
$$

This one line is in nearly every large network of today, in those for pictures as well as in language models. When we build an LLM, you'll find it twice in each block.

::: tip Try it
In the second figure, set "Each adds" to 0. What do 40 layers do then? And with 1, does the road still help?
:::

## In the project

The plus sign is in the middle of `forward`. That's all there is to it:

<<< @/code/projects/ai/steps/21-residual-connections/src/deep.zig#deep

For $x + f(x)$, both must have the same size. That's why all the middle layers are equally wide.

And because the [graph](/ai/deeper-networks/18-autograd) keeps a slope for everything, not just for the weights, you can simply look at how large it is in each layer:

<<< @/code/projects/ai/steps/21-residual-connections/src/deep.zig#size

```sh
zig build run -- fade     # the slopes on their way back through 48 layers
zig build run -- stack    # what comes out of more and more layers
zig build run -- spiral   # two networks with 20 layers learn side by side
```

The last one has a lot to calculate. It runs more smoothly with `-Doptimize=ReleaseFast`.

<<< @/code/projects/ai/steps/21-residual-connections/src/main.zig#spiral

The first test shows how easy doing nothing has become: thirty layers whose weights are all 0 give exactly the same answer as none at all.

<<< @/code/projects/ai/steps/21-residual-connections/src/deep.zig#test

`deep.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/21-residual-connections`.

::: code-group
<<< @/code/projects/ai/steps/21-residual-connections/src/deep.zig [deep.zig]
<<< @/code/projects/ai/steps/21-residual-connections/src/main.zig [main.zig]
:::

That's the end of this stage. You have a graph that finds every slope, an optimizer, and networks that can be as deep as you like. In the next stage, they get to see pictures.

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/deeper-networks/21-residual-connections) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
