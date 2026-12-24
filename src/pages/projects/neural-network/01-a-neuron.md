---
title: "A neuron"
description: "What a model is, vectors and the dot product, weights and a bias, the line a neuron draws between yes and no, and a proof that one neuron can't answer every question."
group: "A neural network"
order: 1
step: 01-neuron
---

# A neuron

Every program so far had rules you wrote. In this project you write a program that finds its own: you give it
examples, and it works out the numbers that fit them. By the end, `neuro` reads a sentence and says which words are
nouns and which are verbs, and writes sentences of its own. All of it is Zig you wrote, with no library: the arrays
NumPy gives a Python programmer, the tables pandas gives, and the network that TensorFlow or PyTorch gives.

It needs mathematics, and this project teaches that too, from multiplying and adding. Every formula is worked out with
small numbers you can check on paper, then run.

```mermaid
flowchart LR
  A[1-2 a neuron<br/>that learns] --> B[3-4 arrays<br/>and layers]
  B --> C[5-6 probability and<br/>backpropagation]
  C --> D[7-8 tables<br/>and data]
  D --> E[9 a tagger]
  E --> F[10 a writer]
```

<img class="lesson-art" src="/art/agama-neuro.svg" alt="Agama, the course's lizard, pointing at a small network of circles joined by lines" width="400" height="300" />

It builds on [Arrays and slices](/guide/basics/08-arrays-and-slices), [Structs](/guide/structure/10-structs),
[Allocators](/guide/memory/17-the-stack-and-the-heap) and [seeded randomness](/guide/chance-and-computer-riders/39-seeded-randomness).

## A model

A **model** is a function with numbers in it that can be changed. The simplest is a straight line:

```text
y = w × x + b
```

`x` goes in and `y` comes out. `w` and `b` belong to the function itself: `w`, the **weight**, says how much `x`
matters, and `b`, the **bias**, is what you get when `x` is 0. With `w` = 2 and `b` = 1, an `x` of 3 gives 7.

In school you're given `w` and `b` and asked for `y`. A model that learns turns this around: you have many pairs of
`x` and `y`, and look for the `w` and `b` that fit. A language model with billions of weights is the same idea with
more numbers in it.

## Vectors and the dot product

Most questions need more than one number. A **vector** is a list of numbers, such as `[1, 2]`: in Zig, a slice of
`f32`.

The **dot product** of two vectors multiplies them place by place and adds up the results:

```text
a · b = a₁b₁ + a₂b₂ + … + aₙbₙ

[1, 2] · [0.5, -1] = 1 × 0.5 + 2 × (-1) = -1.5
```

<<< @/code/projects/neuro/steps/01-neuron/src/neuron.zig#dot

Python's `np.dot(a, b)` is this loop. What does the number mean? Think of the weights as opinions about each input:

- a **positive** weight says "this input is a reason for yes", and a large one, a strong reason;
- a **negative** weight says "this is a reason for no";
- a weight **near 0** says "this doesn't matter".

There's a picture of it too. Draw both vectors as arrows from the same point. Their dot product is the two lengths
multiplied, times the cosine of the angle between them:

```text
a · b = |a| × |b| × cos(angle)        |a| = √(a · a), the arrow's length
```

It's largest when they point the same way, 0 when they're at right angles, and negative when they point apart. So a
neuron measures how much its inputs *look like* its weights. [A tagger](/projects/neural-network/09-a-tagger) uses
this formula to compare words.

## One neuron

A **neuron** is a dot product plus a bias. This one answers yes when the sum is above 0:

<<< @/code/projects/neuro/steps/01-neuron/src/neuron.zig#neuron

The bias decides how much evidence is enough. Take a rider deciding whether to attack, from two inputs that are 1 or 0:
are the legs fresh, and is the finish near? With both weights 1, the sum of the evidence is 0, 1 or 2. A bias of -1.5
needs both; a bias of -0.5 needs either:

```text
$ zig build run
fresh near   careful      bold
    0    0   -1.5 no     -0.5 no
    0    1   -0.5 no      0.5 yes
    1    0   -0.5 no      0.5 yes
    1    1    0.5 yes     1.5 yes

best neuron for both:        4 of 4 right
best neuron for exactly one: 3 of 4 right
```

## The mathematics: what one neuron can't do

The last line of that output is a question no neuron gets right: "**exactly one** of the two", also called XOR.
`bestScore` tried 68,921 neurons (41 × 41 × 41 choices of two weights and a bias) and none answers all four cases.
Trying isn't proving, though: maybe the right weights lie between the ones it tried. Here is the proof.

Suppose there were such a neuron. Write down what each case asks of it:

```text
inputs 0 0 → no      b ≤ 0                  (1)
inputs 0 1 → yes     w₂ + b > 0             (2)
inputs 1 0 → yes     w₁ + b > 0             (3)
inputs 1 1 → no      w₁ + w₂ + b ≤ 0        (4)
```

Add (2) and (3): `w₁ + w₂ + 2b > 0`. Take away `w₁ + w₂ + b`, which (4) says is 0 or less: what's left, `b`, must be
above 0. But (1) says it's 0 or less. Both can't be true, so no such neuron exists.

The picture says the same. Put the four cases at the corners of a square. A neuron's yes and no meet where its sum is
exactly 0, `w₁x₁ + w₂x₂ + b = 0`, and that's the equation of a straight line: everything on one side is yes. For
"both", one line cuts off one corner. For "exactly one", the two yes corners are opposite each other, and no straight
line has both on one side and the other two on the other.

This stopped people for years: in 1969 a book by Marvin Minsky and Seymour Papert, *Perceptrons*, worked out what
single layers can't do. The way past it is [more than one layer](/projects/neural-network/04-layers).

::: tip Try it
Find weights by hand for "fresh legs, but **not** near the finish" (yes only for 1 0). Then check them with a test.
:::

## In the project

The table above, from two neurons whose weights were chosen by hand:

<<< @/code/projects/neuro/steps/01-neuron/src/main.zig#table

The tests check the arithmetic, and that the search finds 4 and 3:

<<< @/code/projects/neuro/steps/01-neuron/src/neuron.zig#test

The project's files:

::: code-group
<<< @/code/projects/neuro/steps/01-neuron/src/neuron.zig [neuron.zig]
<<< @/code/projects/neuro/steps/01-neuron/src/main.zig [main.zig]
<<< @/code/projects/neuro/steps/01-neuron/build.zig [build.zig]
<<< @/code/projects/neuro/steps/01-neuron/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/neural-network/01-a-neuron) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
