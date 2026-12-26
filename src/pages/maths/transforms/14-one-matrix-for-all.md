---
title: "One matrix for all"
description: "Why every point in computer graphics gets an extra 1: moving as a matrix, a whole chain of changes in one, turning round any point, undoing, and what a camera really is."
group: "Transforms"
order: 3
step: 14-one-matrix-for-all
---

# One matrix for all

Your 2 × 2 matrix can do a lot, but it can't move anything. The point 0, 0 always stays where it is. So for every object you'd keep a matrix *and* an arrow, and with five
changes in a row you'd have a mess of both.

There's a trick to it, and nearly every game and every graphics card uses it. It costs one number.

## An extra 1

You know from the [café](/maths/transforms/12-what-a-matrix-is) that a matrix times a list takes so many of the first column, so many of the second, and adds them up. To move by 3, 1,
you'd need a column that's added **exactly once**, whatever the point is.

So give the matrix a third column, and give every point a third number that's always 1:

$$
\begin{pmatrix} 1 & 0 & 3 \\ 0 & 1 & 1 \\ 0 & 0 & 1 \end{pmatrix}
\begin{pmatrix} x \\ y \\ 1 \end{pmatrix}
= x \begin{pmatrix} 1 \\ 0 \\ 0 \end{pmatrix} + y \begin{pmatrix} 0 \\ 1 \\ 0 \end{pmatrix} + 1 \begin{pmatrix} 3 \\ 1 \\ 1 \end{pmatrix}
= \begin{pmatrix} x + 3 \\ y + 1 \\ 1 \end{pmatrix}
$$

The point has moved. The last row, 0 0 1, only makes sure that a 1 comes out again, so the next matrix can use it too.

The first two columns are still the two arrows from last time. So everything fits in one place:

$$
\begin{pmatrix} \cos(a) & -\sin(a) & \text{right} \\ \sin(a) & \cos(a) & \text{up} \\ 0 & 0 & 1 \end{pmatrix}
$$

Read a matrix like that from right to left. The third column says where the drawing's 0, 0 is now, and the other two say how it's turned and how large it is.

## Move and turn, turn and move

Now the order matters even more, and you can see why:

<play-order />

A turn always goes round 0, 0. If the drawing is still there, it turns on the spot. If it has moved away already, the turn swings it round like a stone on a string.

Neither is wrong. A wheel turns on the spot and then moves. A planet moves out and then turns.

## Round any point

And if you want to turn something round its own middle, wherever it is? Bring the middle to 0, 0, turn, and bring it back:

$$
\text{move back} \cdot \text{turn} \cdot \text{move to } 0, 0
$$

That's three changes, and still only one matrix. The same trick scales round a corner, or zooms in on the mouse pointer.

## Undoing

Put on your socks, then your shoes. To undo it, you take off the **shoes first**. With matrices it's the same: undo each change, the last one first.

- A move by 3, 1 is undone by a move by -3, -1.
- A turn by 40 degrees is undone by a turn by -40.
- Twice as large is undone by half as large.

## A camera

There's no camera in a game, and nothing moves in front of it. There are only points, and a matrix that puts them on the screen.

If the camera goes 3 to the right, everything on the screen goes 3 to the left. So a camera's matrix is the **undoing** of its own place: move the world the other way, and
then make it larger or smaller to zoom.

When you click on the screen, you need the way back: which point in the world is under the mouse? You undo the camera.

::: tip Try it
A camera is at 3, 1 and shows everything twice as large. Where on the screen is the point 5, 2? And which point in the world is at 0, 4 on the screen? Work both out by hand first.
:::

## In the project

There's hardly anything new to write. The `Table` from the café is a matrix of any size, so a 3 × 3 one is there already:

<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/place.zig#place

`chain` takes the changes in the order you do them, so you don't need to think from right to left:

<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/place.zig#chain

An F, put at 3, 1 and turned in two ways, and then seen by three cameras:

<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/main.zig#six

```text
$ zig build run
in its place             turned                   turned round its middle

                               #
                               #  #
               ##              #######                          #
               ####                                             #  #
               ##                                               #######





camera on it             camera to its left       camera tilted


                                                             #
        ########                        #######             ######
        ##                              ##                 ##    ###
        ######                          #####             ######
        ##                              ##              ###
        ##                              ##               #
```

"Turned" went round the middle of the picture, and "turned round its middle" stayed where it was. In the second row the F never moves. Only the camera does. When it goes
to the left, the F is on the right.

With `move`, five changes run in one matrix. The F spins, it travels in a circle, and the camera zooms:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/main.zig#move

Change the order of two lines and look at what happens. You learn more from that than from any formula.

<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/place.zig#test

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/place.zig [place.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/table.zig [table.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/matrix.zig [matrix.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/vector.zig [vector.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/hit.zig [hit.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/triangle.zig [triangle.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/cube.zig [cube.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/ball.zig [ball.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/turn.zig [turn.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/wave.zig [wave.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/canvas.zig [canvas.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/direction.zig [direction.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/circle.zig [circle.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/build.zig [build.zig]
<<< @/code/projects/gfx/steps/14-one-matrix-for-all/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/transforms/14-one-matrix-for-all) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
