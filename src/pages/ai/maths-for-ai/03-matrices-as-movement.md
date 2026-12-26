---
title: "Matrices as movement"
description: "What a matrix does to a whole space at once, why two in a row are one, what happens when you use the same one again and again, how a space gets flat, and how a matrix goes from many numbers to few."
group: "Maths for AI"
order: 3
step: 03-matrices-as-movement
---

# Matrices as movement

In [Arrays](/projects/neural-network/03-arrays) you multiplied matrices, row by column. You can do it now, and your program does it fast. But what's it for? A network has hundreds of matrices. If all you see are tables of numbers, you'll never understand what goes on inside.

So here's a picture that helps: **a matrix is a movement.** It takes every point there is and puts it somewhere else.

If rows and columns are still new to you, begin with [What a matrix is](/maths/transforms/12-what-a-matrix-is). And in [Move, scale, turn](/maths/transforms/13-move-scale-turn) you'll find the four numbers of a turn. Here we look at the whole space.

## The whole paper moves

Take a sheet of squared paper, and a matrix with two rows and two columns. Its first column says where the point 1, 0 goes, and its second column where 0, 1 goes. All the others follow. The point 3, 2 is 3 of the first and 2 of the second, before the move and after it:

$$
\begin{pmatrix} 1 & 1 \\ 0 & 1 \end{pmatrix}
\begin{pmatrix} 3 \\ 2 \end{pmatrix}
= 3 \begin{pmatrix} 1 \\ 0 \end{pmatrix} + 2 \begin{pmatrix} 1 \\ 1 \end{pmatrix}
= \begin{pmatrix} 5 \\ 2 \end{pmatrix}
$$

<play-space />

Watch the lines of the paper. They turn, they slant, they move apart. But three things are always the same:

- **Straight lines stay straight.**
- Lines that are equally far apart stay equally far apart.
- The middle, 0, 0, doesn't move.

A movement like this is called **linear**, from the word for line. Every matrix is one, and each such movement has its matrix. So a matrix can't do everything: it never bends the paper. Keep that in mind, we'll need it at the end.

## Two in a row are one

First one matrix, then another. Multiply the two, and you get a single matrix that does both at once. That's what multiplying matrices **means**: do one after the other.

You can check it. A turn by 30 degrees, three times over, has to be the same as one by 90:

```text
turned by 30 three times     turned by 90
   0.000   -1.000             0.000   -1.000
   1.000    0.000             1.000    0.000
```

It's written from right to left: in $B A x$, the point $x$ meets $A$ first. And the order matters. Put on your socks and then your shoes, or the other way round.

## The same one, again and again

Now take one matrix and use it 60 times. Each time it turns the point a little, and makes it a little longer or shorter:

<play-again />

It's very hard to keep the point in the picture. If it gets 0.95 times as long each time, it's soon in the middle. At 1.05 it shoots out. Only at exactly 1 does it stay:

```text
longer by   10 times   50 times    100 times
      0.9    0.34868    0.00515    0.00003
        1    1.00000    1.00000    1.00000
      1.1    2.59374  117.39085 13780.61234
```

That isn't a game with numbers. In a deep network, each layer multiplies by a matrix. In a network that reads a text word by word, it's even the same matrix for every word. If what goes through it gets a little smaller each time, nothing arrives at the end. If it gets a little larger, the numbers explode. Many inventions you'll meet on this path are there to prevent just that.

## Flat

There's one kind of movement you can't undo. Take this matrix:

$$
\begin{pmatrix} 1 & 2 \\ 0.5 & 1 \end{pmatrix}
$$

Its two columns point in the same direction: the second is just twice the first. So whatever you add up from them, you always land on that one line. The whole paper gets pressed onto it:

<play-flatten />

```text
  2,  0 goes to 2, 1
  0,  1 goes to 2, 1
  4, -1 goes to 2, 1
```

Three different points, one place. If somebody only tells you "2, 1", you can't say which one it was. **Something has been lost**, and no matrix in the world brings it back.

How do you see it coming? By the area. Every matrix makes all areas larger by the same number, its [determinant](/maths/transforms/13-move-scale-turn#how-much-larger):

$$
\det \begin{pmatrix} a & c \\ b & d \end{pmatrix} = a d - b c
$$

Here it's $1 \times 1 - 0.5 \times 2 = 0$. If it isn't 0, there's a way back, the **inverse** matrix. For two by two you can write it down:

$$
\begin{pmatrix} a & c \\ b & d \end{pmatrix}^{-1} = \frac{1}{ad - bc} \begin{pmatrix} d & -c \\ -b & a \end{pmatrix}
$$

You see the determinant below the line. If it's 0, you'd have to divide by 0.

How many directions are left after the move is called the **rank**. Our paper had two, and after this matrix there's one, so its rank is 1.

## From many numbers to few

So far, two numbers went in and two came out. It doesn't have to be like that. The columns tell you how many go in, and the rows how many come out. **A matrix with 2 rows and 3 columns takes a space with three directions to flat paper.** That's what every camera does:

<play-cube />

Something is lost here too, of course: how far away the corners are. But it's a good picture of a cube, if you hold the camera well.

Networks do this all the time. A picture of 28 × 28 pixels is 784 numbers. So you can see it as **one point** in a space with 784 directions. Nobody can imagine such a space, but you can calculate in it just as with two. A first layer with 128 neurons has a matrix with 128 rows and 784 columns, and takes that point to a space with 128 directions. Learning means: turn the matrix until what matters is still there, and what's lost is what nobody needs.

A single [neuron](/projects/neural-network/01-a-neuron) without its bias is the smallest case: one row. From many numbers, one is left.

## Why it needs a bend

And now what we kept in mind. Two matrices in a row are one matrix. So are three, and a hundred. If a network were made only of matrices, you could multiply them all together, and a hundred layers would be **one single layer**:

```text
two layers: { 5, 1, 4 }, then { 3 }
in one:     { 3 }, with the weights { 3, -3 }
```

That's why there's something between the layers that isn't a matrix, and it may be very simple: for instance, "everything below 0 becomes 0". It folds the paper. That's all it takes, and [Layers](/projects/neural-network/04-layers) shows what it can do.

::: tip Try it
Which 2 × 2 matrix puts the shadow of everything straight down onto the level line, so that 3, 2 goes to 3, 0? What's its determinant? And what do you get if you use it twice in a row?
:::

## In the project

Zig can do something nice here. We make the shape part of the **type**. `Matrix(2, 3)` is a different type from `Matrix(3, 2)`, so if two shapes don't fit, the program isn't even built:

<<< @/code/projects/ai/steps/03-matrices-as-movement/src/matrix.zig#matrix

`times` takes a `Matrix(columns, wide)`: it must have as many rows as this one has columns. That's the rule about the middle numbers, and now the compiler checks it. In the neural network project, a matrix is a slice and two numbers, so a wrong shape only shows while the program runs.

Everything about two by two:

<<< @/code/projects/ai/steps/03-matrices-as-movement/src/matrix.zig#square

`back` gives `null` if there's no way back. You can't forget to ask, because Zig won't let you use a `?Square` like a `Square`.

And Agama is a list of corners. Lines stay straight, so it's enough to move the corners:

<<< @/code/projects/ai/steps/03-matrices-as-movement/src/agama.zig#agama

```text
$ zig build run
Agama, and turned by 90 degrees
                        |
                    ### |
                   ## ##|
                   #   #|
                   ##  ##
                    #   ######   ...
                  ..#...######.... ....
             ...... #   #          ....
---------..........-#...#....-......-------------
       .....      . #.  ### .  .
                 .. ##  | #### .
                 ....#  ######..
                     ## #
                      ####
                       ###
                        ##
                        |#
```

```sh
zig build run -- space     # the paper and Agama, moved by five matrices
zig build run -- again     # one matrix, 60 times over
zig build run -- flatten   # two points that become one
zig build run -- cube      # from three numbers to two
```

The cube shows how short this gets when the types do the thinking: a corner has three numbers, `camera` is a `Matrix(2, 3)`, and so what comes out has two.

<<< @/code/projects/ai/steps/03-matrices-as-movement/src/main.zig#cube

<<< @/code/projects/ai/steps/03-matrices-as-movement/src/matrix.zig#test

`matrix.zig` and `agama.zig` are new in this step, and `plot.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/03-matrices-as-movement`.

::: code-group
<<< @/code/projects/ai/steps/03-matrices-as-movement/src/matrix.zig [matrix.zig]
<<< @/code/projects/ai/steps/03-matrices-as-movement/src/agama.zig [agama.zig]
<<< @/code/projects/ai/steps/03-matrices-as-movement/src/plot.zig [plot.zig]
<<< @/code/projects/ai/steps/03-matrices-as-movement/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/maths-for-ai/03-matrices-as-movement) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
