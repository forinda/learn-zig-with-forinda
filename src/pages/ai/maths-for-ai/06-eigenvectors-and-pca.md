---
title: "Eigenvectors and PCA"
description: "The directions a matrix only stretches, how to find them by using it again and again, and how 24 words with 8 numbers each become a picture you can look at."
group: "Maths for AI"
order: 6
step: 06-eigenvectors-and-pca
---

# Eigenvectors and PCA

In [A tagger](/projects/neural-network/09-a-tagger), a network gave 8 numbers to each word. Which words lie close together? You can't look at 8 dimensions. A screen has two.

So you have to leave something out, but as little as possible. For this you need the directions in which the words **differ most**. And these are special directions of a matrix.

## Directions that only stretch

A [matrix moves the whole space](/ai/maths-for-ai/03-matrices-as-movement). Most arrows point somewhere else afterwards. But try this with the matrix $\begin{pmatrix} 2 & 1 \\ 1 & 2 \end{pmatrix}$:

$$
\begin{pmatrix} 2 & 1 \\ 1 & 2 \end{pmatrix} \begin{pmatrix} 1 \\ 0 \end{pmatrix} = \begin{pmatrix} 2 \\ 1 \end{pmatrix}
\qquad
\begin{pmatrix} 2 & 1 \\ 1 & 2 \end{pmatrix} \begin{pmatrix} 1 \\ 1 \end{pmatrix} = \begin{pmatrix} 3 \\ 3 \end{pmatrix}
$$

The first arrow turns. The second one keeps its direction and only gets three times as long. Such a direction is called an **eigenvector** of the matrix, and the 3 is its **eigenvalue**. "Eigen" is German for "own": they're the matrix's own directions. As a formula, with $\lambda$ (lambda) for the number:

$$
A v = \lambda v
$$

On the left there's a matrix, on the right only a number. In this direction, all the work of the matrix is a single multiplication.

<play-stretch />

Our matrix has a second one: $1, -1$ becomes $1, -1$. So its eigenvalue is 1. A quarter turn has none, since it turns every arrow. The matrix in the middle pushes everything sideways, and has only one.

But if a matrix is its own **mirror image** along the diagonal, as ours is, everything goes well. Then it always has as many of these directions as it has rows, and they stand at right angles to each other. The matrices in this step are all like that.

## Again and again

How do you find them? With the simplest idea there is: take any arrow, and use the matrix again and again.

```text
again and again, from 1, 0
0       1,    0     0.00 degrees
1       2,    1    26.57 degrees
2       5,    4    38.66 degrees
3      14,   13    42.88 degrees
4      41,   40    44.29 degrees
5     122,  121    44.76 degrees
6     365,  364    44.92 degrees
```

It swings to 45 degrees, the direction with the 3. Why? You can put together any arrow from the two directions. One part gets three times as long each time, the other only once as long. After 6 times, that's 729 to 1. The stronger one wins.

<play-power />

This is called **power iteration**. So that the numbers don't get huge, you make the arrow 1 long after each step.

It's also how you get to the second direction: take away from the matrix what it does in the first one. Then the second one is the strongest, and you do it all again.

## Where does data differ most?

Now to the points. Imagine a cloud, and a line through its middle. Each point casts a **shadow** onto the line, with the dot product. If the shadows lie far apart, you can tell the points from each other by them. If they all lie in one place, the line shows nothing.

<play-cloud />

How far they lie apart is measured by the average of their squared distances from the middle. It's called the **variance**. We'll simply say spread. You're looking for the direction in which it's largest.

You could try all of them, as in the figure. With 8 dimensions that's hopeless. But there's a matrix that knows the spread for every direction. For each two columns $a$ and $b$ of the data, it holds the average of

$$
(a - \text{middle of } a) \times (b - \text{middle of } b)
$$

It's called the **covariance matrix**. If two columns are often above their middle together, the number is positive. If one is above when the other is below, it's negative. On the diagonal is the spread of each column itself. And for an arrow $v$ of length 1, the spread along it is $v \cdot C v$.

Where's that largest? Along the direction $C$ stretches most, and the spread there is exactly its eigenvalue. So to find the best view of your data:

1. Take the middle away from each column.
2. Work out the covariance matrix. It's its own mirror image, so all goes well.
3. Find its strongest directions, by power iteration.
4. The dot products with them are the new coordinates.

That's **principal component analysis**, or **PCA**.

## 24 words

Here are the 8 numbers per word that the tagger of the neural network project has learned. They're the real ones, from a run of it:

```text
the 8 directions of the words, and how much of the spread each one has
1   0.529   43.9%  after 56 rounds
2   0.409   34.0%  after 18 rounds
3   0.133   11.1%  after 44 rounds
4   0.092    7.7%  after 14 rounds
5   0.023    1.9%  after 18 rounds
6   0.009    0.7%  after 23 rounds
7   0.004    0.4%  after 74 rounds
8   0.004    0.3%  after 2 rounds
```

The first two together hold **77.9%** of the spread. So a flat picture shows more than three quarters of what makes the words different. And look what's in it:

<play-words />

The determiners *the*, *every* and *that* are almost one point, and so are the prepositions *near* and *with*. *can* and *will* have a place of their own. The verbs *sees*, *likes* and *wins* lie together, and the nouns stand in a row. At its end are *climb*, *sprint*, *race* and *ride*, which can be nouns or verbs. All of that was in the 8 numbers, and you couldn't see it.

Three things to be careful with:

- **What's missing is missing.** 22% of the spread isn't in the picture. Two words that lie together here may be far apart in a third direction. Always look at the share first.
- **Differing isn't the same as mattering.** PCA doesn't know what the numbers are for. If one column is in metres and another in millimetres, the millimetres win.
- **The sign is by chance.** An arrow and its opposite are the same direction. So the picture may be turned over with another program.

::: tip Try it
For the matrix $\begin{pmatrix} 5 & 0 \\ 0 & 2 \end{pmatrix}$, you can see both directions and both numbers without working anything out. Where do 1, 1 and then its next places end up?
:::

## In the project

`strongest` is power iteration. It stops when the arrow doesn't turn any more. `without` takes a direction out of the matrix:

<<< @/code/projects/ai/steps/06-eigenvectors-and-pca/src/eigen.zig#strongest

For the data, the middle and the covariance:

<<< @/code/projects/ai/steps/06-eigenvectors-and-pca/src/eigen.zig#spread

With that, the picture of the words is a few lines:

<<< @/code/projects/ai/steps/06-eigenvectors-and-pca/src/main.zig#picture

`Plot` gets a function `text` that writes a word at a place, and moves it up or down if there's one already.

```sh
zig build run -- around   # an arrow goes round, and stops where it's only stretched
zig build run -- power    # from five starts to the same line
zig build run -- cloud    # shadows on a turning line
zig build run -- words    # from two of the eight numbers to the best view
```

<<< @/code/projects/ai/steps/06-eigenvectors-and-pca/src/main.zig#cloud

The tests check that `strongest` only stretches, that no other direction shows more, and that a cloud far from 0, 0 makes no difference:

<<< @/code/projects/ai/steps/06-eigenvectors-and-pca/src/eigen.zig#test

`eigen.zig` and `words.zig` are new in this step, and `plot.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/06-eigenvectors-and-pca`.

::: code-group
<<< @/code/projects/ai/steps/06-eigenvectors-and-pca/src/eigen.zig [eigen.zig]
<<< @/code/projects/ai/steps/06-eigenvectors-and-pca/src/words.zig [words.zig]
<<< @/code/projects/ai/steps/06-eigenvectors-and-pca/src/plot.zig [plot.zig]
<<< @/code/projects/ai/steps/06-eigenvectors-and-pca/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/maths-for-ai/06-eigenvectors-and-pca) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
