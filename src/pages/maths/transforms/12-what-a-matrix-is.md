---
title: "What a matrix is"
description: "Matrices from the start: rows, columns and shapes, a matrix times a list, a matrix times a matrix, which sizes fit, and why the order matters. No drawing yet, only a small café."
group: "Transforms"
order: 1
step: 12-what-a-matrix-is
---

# What a matrix is

You run a small café with two drinks. You know what goes into each one, and you know what people ordered. How much milk do you have to buy?

You could work it out line by line. But this kind of sum turns up everywhere, in games, in graphics and in every neural network, so people made a tool for it.

## Rows and columns

Here's what one cup needs, in spoons:

| | Coffee | Cocoa |
| --- | --- | --- |
| Milk | 1 | 3 |
| Sugar | 2 | 1 |
| Chocolate | 0 | 2 |

Leave out the names and keep the numbers. That's a **matrix**: numbers in rows and columns.

$$
\begin{pmatrix} 1 & 3 \\ 2 & 1 \\ 0 & 2 \end{pmatrix}
$$

It has 3 rows and 2 columns, so it's a **3 × 2** matrix. Always rows first, then columns.

The names are gone from the paper, but not from your head. Here a **row** is an ingredient, and a **column** is a drink. With any matrix, ask that first: what is a row, and what is a column?

## A matrix times a list

Somebody orders 3 coffees and 2 cocoas. For the milk, go along the milk row: 1 spoon for each of the 3 coffees and 3 spoons for each of the 2 cocoas.

$$
\begin{aligned}
\text{milk} &= 1 \times 3 + 3 \times 2 = 9 \\
\text{sugar} &= 2 \times 3 + 1 \times 2 = 8 \\
\text{chocolate} &= 0 \times 3 + 2 \times 2 = 4
\end{aligned}
$$

Written as one thing, with the order as a column:

$$
\begin{pmatrix} 1 & 3 \\ 2 & 1 \\ 0 & 2 \end{pmatrix}
\begin{pmatrix} 3 \\ 2 \end{pmatrix}
= \begin{pmatrix} 9 \\ 8 \\ 4 \end{pmatrix}
$$

Each row times the order, pair by pair, and added up. You know that sum: it's the [dot product](/maths/vectors/09-dot-product). So a matrix times a list is one dot product for each row.

## The same thing by columns

There's a second way to see it. The coffee column is everything one coffee needs. So take that column 3 times and the cocoa column 2 times:

$$
3 \begin{pmatrix} 1 \\ 2 \\ 0 \end{pmatrix} + 2 \begin{pmatrix} 3 \\ 1 \\ 2 \end{pmatrix} = \begin{pmatrix} 9 \\ 8 \\ 4 \end{pmatrix}
$$

The same numbers are multiplied, and the answer is the same. **By rows** is how you work it out. **By columns** is how you see what it means: each column says what *one* of something brings along. The next step is built on that.

## A matrix times a matrix

Now there's an order for Monday and one for Tuesday. Put them side by side, and the orders are a matrix as well. Do Monday's column, then Tuesday's, and put the answers side by side again.

That's all multiplying matrices is: the same sum, once for each column.

<play-product />

To get the number in some row and column of the answer, take **that row** of the left matrix and **that column** of the right one.

## Which sizes fit?

A row has a number for each drink. So the order must have a number for each drink too. If it has three, the sum makes no sense.

Write the two shapes next to each other. The numbers in the middle must be the same, and they disappear:

$$
(3 \times \mathbf{2}) \cdot (\mathbf{2} \times 2) \to 3 \times 2
$$

::: warning The order matters
With numbers, 2 × 3 is 3 × 2. With matrices, turning them round usually gives another answer, or none. The other way round here is (2 × 2) times (3 × 2): the middle says 2 and 3, and that doesn't fit.
:::

There's also a matrix that changes nothing, as 1 does for numbers. It has ones from the top left to the bottom right and zeros everywhere else, and it's called the **identity**:

$$
\begin{pmatrix} 1 & 3 \\ 2 & 1 \\ 0 & 2 \end{pmatrix}
\begin{pmatrix} 1 & 0 \\ 0 & 1 \end{pmatrix}
= \begin{pmatrix} 1 & 3 \\ 2 & 1 \\ 0 & 2 \end{pmatrix}
$$

Its columns are the orders "one coffee" and "one cocoa". So of course you get the two columns back.

::: tip Try it
What's one spoon of each ingredient worth to you? Write three prices as a matrix with one row, 1 × 3. Which of these fits: prices times needs, or needs times prices? What does the answer tell you?
:::

## In the project

In Zig, the shape can be a part of the type:

<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/table.zig#table

`apply` is the matrix times a list, and `times` is the matrix times a matrix. Look at the types: `Table(columns, n)` goes in, and `Table(rows, n)` comes out. The rule about the numbers in the middle is written right there.

The café is three matrices:

<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/main.zig#cafe

The third one holds the prices. It's multiplied by the answer of the first two, so three questions follow each other: how many cups, how many spoons, how much money.

<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/main.zig#print

```text
$ zig build run
3 coffees and 2 cocoas need
      milk 9
     sugar 8
 chocolate 4

           Mon Tue
      milk   9  13
     sugar   8   6
 chocolate   4   8
      cost  38  56
```

And if you multiply in the wrong order? `total.times(3, prices)` never gets to run:

```text
src/main.zig:42:33: error: expected type 'table.Table(2,3)', found 'table.Table(1,3)'
    const cost = total.times(3, prices);
                                ^~~~~~
```

In Python you'd find that out while the program runs. Here the compiler knows the shapes.

With `move`, the program works out the product one number at a time, like the figure above:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/main.zig#move

<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/table.zig#test

What has this to do with drawing? Next, a column isn't a drink but an **arrow**, and the matrix moves a whole picture.

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/table.zig [table.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/vector.zig [vector.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/hit.zig [hit.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/triangle.zig [triangle.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/cube.zig [cube.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/ball.zig [ball.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/turn.zig [turn.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/wave.zig [wave.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/canvas.zig [canvas.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/direction.zig [direction.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/circle.zig [circle.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/build.zig [build.zig]
<<< @/code/projects/gfx/steps/12-what-a-matrix-is/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/transforms/12-what-a-matrix-is) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
