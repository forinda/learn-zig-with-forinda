---
title: "Move, scale, turn"
description: "The 2 × 2 matrix as two arrows: scaling, turning, mirroring and slanting with one function, several changes in one matrix, why the order matters, and what the determinant says."
group: "Transforms"
order: 2
step: 13-move-scale-turn
---

# Move, scale, turn

A game draws the same tree a hundred times: larger, smaller, leaning, facing the other way. You can already turn a drawing. Now you want
to scale it, mirror it and slant it too, and sometimes all at once.

You could write a function for each. But one 2 × 2 [matrix](/maths/transforms/12-what-a-matrix-is) does them all, with only four numbers.

## Two arrows are enough

Remember how [turning](/maths/angles/06-adding-angles) worked. A point at 3, 2 is 3 times "one across" and 2 times "one up". Turn the paper, and it's
still 3 of the first arrow and 2 of the second. You only had to know where the **two arrows** went.

Nothing in that needs a turn. Send the two arrows wherever you like, and the whole drawing follows:

<play-matrix />

Put those two arrows side by side, and you have a matrix. In the café a column was what one coffee needs. Here the first column is where "one across" ends, and the second is where "one up" ends:

$$
\begin{pmatrix} a_x & u_x \\ a_y & u_y \end{pmatrix}
\begin{pmatrix} x \\ y \end{pmatrix}
= x \begin{pmatrix} a_x \\ a_y \end{pmatrix} + y \begin{pmatrix} u_x \\ u_y \end{pmatrix}
$$

Read it out: `x` of the first arrow, plus `y` of the second. In Zig that's one line, because you have `times` and `plus` already:

<<< @/code/projects/gfx/steps/13-move-scale-turn/src/matrix.zig#matrix

## Four kinds

To find the matrix for a change, ask only where 1, 0 and 0, 1 go. Then write the answers as columns:

$$
\underset{\text{scale}}{\begin{pmatrix} 2 & 0 \\ 0 & 0.5 \end{pmatrix}} \quad
\underset{\text{mirror}}{\begin{pmatrix} -1 & 0 \\ 0 & 1 \end{pmatrix}} \quad
\underset{\text{slant}}{\begin{pmatrix} 1 & 0.5 \\ 0 & 1 \end{pmatrix}}
$$

$$
\text{turn by } a \text{:} \quad \begin{pmatrix} \cos(a) & -\sin(a) \\ \sin(a) & \cos(a) \end{pmatrix}
$$

Many books show the last one as something to learn by heart. You don't need to. Its columns are the two arrows from
[Adding angles](/maths/angles/06-adding-angles).

<<< @/code/projects/gfx/steps/13-move-scale-turn/src/matrix.zig#kinds

Let's do one by hand. The slant puts 3, 2 at

$$
3 \begin{pmatrix} 1 \\ 0 \end{pmatrix} + 2 \begin{pmatrix} 0.5 \\ 1 \end{pmatrix} = \begin{pmatrix} 4 \\ 2 \end{pmatrix}
$$

## Two changes in one

First scale, then turn. You could do both to every point. But a matrix is only two arrows, so do both to the **two arrows** and you have a new matrix that does it
all in one go. That's what `after` does, and it's called **multiplying** matrices.

For a drawing with a thousand corners it's half the work. For ten changes, it's a tenth.

$$
\underset{\text{then turn}}{\begin{pmatrix} 0 & -1 \\ 1 & 0 \end{pmatrix}}
\underset{\text{first scale}}{\begin{pmatrix} 2 & 0 \\ 0 & 1 \end{pmatrix}}
= \begin{pmatrix} 0 & -1 \\ 2 & 0 \end{pmatrix}
$$

It's written from right to left, because the point stands on the right and meets the nearest matrix first.

::: warning The order matters
Two 2 × 2 matrices always fit, both ways round. But the answers are usually **not** the same. Take the point 3, 2. First twice as wide and then a quarter turn: 6, 2 and then
-2, 6. The other way round: -2, 3 and then -4, 3. That's why the function is called `after`: `turn.after(scale)` says which one comes first.
:::

## How much larger?

The cross product of the two arrows is the area of the box they make. That box was 1 large before, so it tells you how many times larger **every** area gets. It's
called the **determinant**:

$$
\det = a_x u_y - a_y u_x
$$

- A turn has 1: nothing gets larger.
- Below 0, the drawing is mirrored. No turn can undo that.
- At 0, both arrows are on one line, and the drawing is flat. Different points ended in the same place, so there's no way back.

::: tip Try it
Which matrix turns a drawing by half a turn? Find it from the two arrows, without sine and cosine. Then mirror a drawing left to right, and after that top to bottom.
Multiply those two matrices. What do you notice?
:::

## And moving?

The page is called "Move, scale, turn", and moving is missing. It has to be. Whatever the matrix, the point 0, 0 is none of the first arrow and none of the second, so it
stays where it is. To move something, you still add an arrow afterwards.

That works, but it spoils the best part: two changes with a move between them don't fit into one matrix. The next step repairs that with a small trick.

## In the project

The drawing is an F, because it looks different in every mirror and every turn. It's three bars, and each bar is two triangles:

<<< @/code/projects/gfx/steps/13-move-scale-turn/src/main.zig#letter

Six matrices, and the same function draws them all:

<<< @/code/projects/gfx/steps/13-move-scale-turn/src/main.zig#six

```text
$ zig build run
as drawn                 scaled                   mirrored



        ########               #############             ########
        ###                    ####                           ###
        ######                 #########                   ######
        ###                    ####                           ###
        ###                    ####                           ###



slanted                  scaled, turned           turned, scaled


                                ##
          ########              ##
         ###                    ##  #               ####
        ######                  ##  #               ####    ###
       ###                       ########           ###################
      ###                        ########



```

Look at the last two. They're made of the same two changes, in a different order. In the first, the F got wider and was then laid on its back, so its arms are
long. In the second, it was laid on its back first, and then it's the stem that got longer.

With `move`, the F flips like a card and turns at the same time:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/13-move-scale-turn/src/main.zig#move

There's no 3D in it. The width goes from 1 through 0 to -1 and back, along a cosine, and your eye does the rest. Coins in old games spin like this.

<<< @/code/projects/gfx/steps/13-move-scale-turn/src/matrix.zig#test

A layer of a neural network does the same sum, with hundreds of arrows of hundreds of numbers each. [Layers](/projects/neural-network/04-layers) shows it.

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/matrix.zig [matrix.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/table.zig [table.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/vector.zig [vector.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/hit.zig [hit.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/triangle.zig [triangle.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/cube.zig [cube.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/ball.zig [ball.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/turn.zig [turn.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/wave.zig [wave.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/canvas.zig [canvas.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/direction.zig [direction.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/circle.zig [circle.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/build.zig [build.zig]
<<< @/code/projects/gfx/steps/13-move-scale-turn/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/transforms/13-move-scale-turn) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
