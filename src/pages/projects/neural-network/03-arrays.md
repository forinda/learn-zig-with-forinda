---
title: "Arrays, as in NumPy"
description: "A matrix type of your own: shapes, views, broadcasting, means along an axis and matrix multiplication, each next to its NumPy, and why the order of the loops makes it three times faster."
group: "A neural network"
order: 3
step: 03-arrays
---

# Arrays, as in NumPy

A network has many neurons, and many numbers for each. Python programmers keep them in **NumPy** arrays and write
`a @ b` or `a - a.mean(axis=0)`. Zig has no such library built in, and this project needs a small part of one, so you
write it. It's worth doing once: afterwards you know what those one-line expressions cost.

## A matrix is a slice and a shape

New to matrices? [What a matrix is](/maths/transforms/12-what-a-matrix-is) starts from the beginning, by hand.

A **matrix** is a grid of numbers. Memory has no grids, only one long row of places, so the numbers go in one slice,
row after row, and the **shape** says how to read it:

```text
  280 310 250
  300 350 265     →   280 310 250 300 350 265        rows 2, cols 3
```

The number in row `r` and column `c` is at `r × cols + c`.

<<< @/code/projects/neuro/steps/03-arrays/src/matrix.zig#matrix

`row` returns a **view**: a slice into the matrix's own memory, not a copy. Writing to it changes the matrix. NumPy's
`a[1]` is a view too, and that surprises people there as well.

The memory comes from an [arena](/guide/memory/17-the-stack-and-the-heap): a network's matrices all live until the program ends,
so they're freed together.

Here are the watts four riders held on three stages, as a 4 × 3 matrix. The rest of the page works on it, with the
NumPy beside it:

```python
watts = np.array([[280, 310, 250], [300, 350, 265], [210, 240, 190], [260, 280, 255]])
```

## Along an axis

"The mean" of a grid can be three things: of everything, of each column, or of each row. NumPy names a direction with
`axis`, and few people remember which is which. Here they have names:

<<< @/code/projects/neuro/steps/03-arrays/src/matrix.zig#mean

```text
mean of each stage                      watts.mean(axis=0)
  262.50  295.00  240.00

mean of each rider                      watts.mean(axis=1)
  280.00
  305.00
  213.33
  265.00
```

`down` goes down the rows and leaves one row; `across` goes across the columns and leaves one column.

## Element by element, and broadcasting

`a - b` on two matrices of the same shape subtracts place by place. NumPy goes further: if one side has a single row,
that row is used for every row of the other. That's **broadcasting**. Taking each stage's mean from each rider's watts is
a 4 × 3 matrix minus a 1 × 3 one:

```text
above or below the stage's mean         watts - watts.mean(axis=0)
   17.50   15.00   10.00
   37.50   55.00   25.00
  -52.50  -55.00  -50.00
   -2.50  -15.00   15.00
```

The rule for each direction: the sizes must be equal, or one of them must be 1. `zip` is the rule in code. The
operation is a parameter known at compile time, so the loop holds the subtraction itself, not a call:

<<< @/code/projects/neuro/steps/03-arrays/src/matrix.zig#zip

Shapes that don't fit are an error you can handle. NumPy raises one too: `operands could not be broadcast together
with shapes (4,3) (2,)`.

## The mathematics: multiplying matrices

The organisers give a climber's prize and a sprinter's prize. Stage 1 counts 0.2 towards the first and 0.5 towards the
second, stage 2 counts 0.7 and 0.1, and stage 3 counts 0.1 and 0.4. A rider's climbing points are then a dot product
of the rider's watts and the first column:

```text
280 × 0.2 + 310 × 0.7 + 250 × 0.1  =  56 + 217 + 25  =  298
```

Doing it for every rider and both prizes is **matrix multiplication**. Each number of the answer is the dot product of
a row on the left and a column on the right:

```text
                   0.2  0.5
280 310 250        0.7  0.1        298.0  271.0
300 350 265   ×    0.1  0.4   =    331.5  291.0
210 240 190                        229.0  205.0
260 280 255                        273.5  260.0

   4 × 3             3 × 2             4 × 2
```

Look at the shapes: the inner two must be equal (3 and 3), because a row and a column must be the same length to
multiply place by place. The outer two are the answer's shape. In symbols, with Σ meaning "add these up for every
`k`":

```text
outᵣ꜀ = Σₖ aᵣₖ × bₖ꜀
```

Two facts to remember. Order matters: `a × b` isn't `b × a`, and one of them may not even have shapes that fit. But
grouping doesn't: `(a × b) × c` equals `a × (b × c)`. [Layers](/projects/neural-network/04-layers) uses the second.

## Two loops, one answer, three times the speed

Written as the definition reads, one dot product at a time:

<<< @/code/projects/neuro/steps/03-arrays/src/matrix.zig#mul-by-definition

It's correct, and slow. Going down a column of `b` jumps a whole row ahead in memory each time, and memory is quick
only when read in order ([Data-oriented design](/guide/shipping/66-data-oriented-design)). The sum can be added up in
another order. Take one number of `a`, and add its share to a whole row of the answer:

<<< @/code/projects/neuro/steps/03-arrays/src/matrix.zig#mul

Now every loop inside goes along a row. The compiler also turns it into vector instructions, several numbers at a time.
Multiplying two 512 × 512 matrices, on a 2.3 GHz Xeon:

```text
$ zig build run -Doptimize=ReleaseFast -- bench
by definition   109 ms   (corner 122.73)
along rows       36 ms   (corner 122.73)
```

NumPy took 2.6 ms for the same size on that machine: 14 times faster again. It hands the work to OpenBLAS, whose loops are
written in assembly, split the matrices into blocks that fit the cache, and use more than one core. For this project's
small matrices, yours is plenty. If you ever need the rest, a BLAS library is C, and
[Part 10](/guide/c-libraries/51-calling-c) showed how to call it.

## Rows into columns, and the largest

Two small ones complete the set. **Transposing** (`a.T`) turns rows into columns:

<<< @/code/projects/neuro/steps/03-arrays/src/matrix.zig#transpose

And `argMax` (`a.argmax()`) says *where* the largest number is, which is how a network's scores become an answer:

<<< @/code/projects/neuro/steps/03-arrays/src/matrix.zig#argmax

| NumPy | Here |
|---|---|
| `np.zeros((4, 3))` | `Matrix.init(arena, 4, 3)` |
| `a[1]` | `a.row(1)` |
| `a - b` | `zip(arena, a, b, sub)` |
| `a.mean(axis=0)` | `mean(arena, a, .down)` |
| `a @ b` | `mul(arena, a, b)` |
| `a.T` | `a.transpose(arena)` |
| `a.argmax()` | `argMax(a.data)` |

::: tip Try it
Make each rider's numbers relative to their own mean instead of the stage's. Which mean do you need, and what's its
shape?
:::

## In the project

`main` works through the riders' watts:

<<< @/code/projects/neuro/steps/03-arrays/src/main.zig#demo

A matrix prints itself with `{f}`, which calls its `format`:

<<< @/code/projects/neuro/steps/03-arrays/src/matrix.zig#format

The project's files:

::: code-group
<<< @/code/projects/neuro/steps/03-arrays/src/matrix.zig [matrix.zig]
<<< @/code/projects/neuro/steps/03-arrays/src/main.zig [main.zig]
<<< @/code/projects/neuro/steps/03-arrays/build.zig [build.zig]
<<< @/code/projects/neuro/steps/03-arrays/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/neural-network/03-arrays) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
