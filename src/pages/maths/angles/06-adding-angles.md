---
title: "Adding angles"
description: "How to turn any point by any angle: two arrows that turn, the formulas for cos(a + b) and sin(a + b), turning round a pivot, and why small turns shouldn't be piled up."
group: "Angles"
order: 6
step: 06-adding-angles
---

# Adding angles

`pointAt` places a point on a circle if you know its angle. But a drawing of a ship is a list of corners, each with an `x`
and a `y`, and nobody wrote down their angles. How do you turn the whole ship?

You could find each corner's angle with [atan2](/maths/angles/04-which-way) and its distance with
[Pythagoras](/maths/angles/01-distance), add the turn, and go back with sine and cosine. It works. But there's a shorter way with
only four multiplications for each point, and every game and every graphics card uses it.

## Turn the arrows, not the point

What does a point at 3, 1 mean? From the middle, go 3 times "one across" and then 1 time "one up". Think of those as two
arrows, each 1 long.

Now put the drawing on a sheet of paper, and turn the paper. The point turns with it, and so do the two arrows. On the paper
nothing changed: the point is still 3 of the first arrow and 1 of the second. So it's enough to know where the **arrows** go.

- "One across" was at angle 0. After a turn by `b` it's at angle `b`: that's $(\cos(b), \sin(b))$.
- "One up" is a quarter turn ahead of it. A quarter turn takes across to up, and up to the *left*, so it's at
  $(-\sin(b), \cos(b))$.

<play-turn />

Take `x` of the first and `y` of the second, and add:

$$
\begin{aligned}
x_{\text{new}} &= x \cos(b) - y \sin(b) \\
y_{\text{new}} &= x \sin(b) + y \cos(b)
\end{aligned}
$$

That's the whole secret. For 3, 1 and a quarter turn, the cosine is 0 and the sine is 1, so the point goes to -1, 3. Draw it
on paper and turn the paper to check.

<<< @/code/projects/gfx/steps/06-adding-angles/src/turn.zig#turned

`turned` asks for the cosine and the sine once. For a drawing with a thousand corners you'd work them out once before the
loop, because they're the same for all of them.

## The formulas for a sum

What if the point was on the circle to begin with, at angle `a`? Then its `x` is cos(a) and its `y` is sin(a). After turning by
`b` it's at angle `a + b`. Put that into the two lines above, and you get two famous formulas for free:

$$
\begin{aligned}
\cos(a + b) &= \cos(a) \cos(b) - \sin(a) \sin(b) \\
\sin(a + b) &= \sin(a) \cos(b) + \cos(a) \sin(b)
\end{aligned}
$$

With them you can work out new values by hand. 75 is 45 + 30, and you know both of those from
[Sine and cosine](/maths/angles/03-sine-and-cosine):

$$
\begin{aligned}
\cos(75^\circ) &= 0.707 \times 0.866 - 0.707 \times 0.5 \\
&= 0.612 - 0.354 \\
&= 0.259 \quad \text{(with the digits that rounding left out)}
\end{aligned}
$$

And notice what isn't true: $\cos(a + b)$ is **not** $\cos(a) + \cos(b)$. For two angles of 0 that would be 2, and no cosine is
larger than 1.

## Round another point

A door turns round its hinge, not round the corner of the map. Move everything so that the hinge is at 0, 0, turn, and move
it back:

<<< @/code/projects/gfx/steps/06-adding-angles/src/turn.zig#around

This idea, moving to a place where the problem is easy and then moving back, returns all through graphics.

::: warning Change both at once
It's tempting to change a point in place:

```zig
p.x = p.x * c - p.y * s;
p.y = p.x * s + p.y * c; // p.x is the new one already
```

The second line needs the **old** `x`. Keep it in a constant first, or build a new point from the old one, as `turned` does.
:::

::: tip Try it
Turn 2, 0 by 90 degrees round the pivot 1, 0, on paper first. Then turn the answer by another 90. Where are you after four of
these?
:::

## In the project

A ship is four corners. To turn it, turn the corners and draw straight edges between them. The points on the edges need no
turning of their own, since a straight line stays straight:

<<< @/code/projects/gfx/steps/06-adding-angles/src/main.zig#picture

```text
$ zig build run
0 degrees


     ###
      ########
       ##    ######
        ##         ##@
       ##    ######
      ########
     ###


60 degrees

              ##@
            #####
         ###   #
       ###     #
    ###       ##
   #########  #
           ## #
            ###
             #

after     360 small turns: 4.0000, -0.0000
after   36000 small turns: 4.0022, -0.0001
after 3600000 small turns: 4.2140, -0.0140
```

It's rough with so few characters, but it's the same ship. Let it spin, and stop it with Ctrl+C:

```sh
zig build run -- move
```

### Don't pile up turns

The last three lines of the output are an experiment. A point at 4, 0 is turned by 1 degree, the answer by 1 degree again, and so
on. After every 360 turns it should be back where it began:

<<< @/code/projects/gfx/steps/06-adding-angles/src/main.zig#drift

An `f32` keeps about 7 digits, so each turn is off by a tiny amount, and here the errors mostly push the same way. At 30 turns a
second, 36,000 take 20 minutes, and nobody would see the difference. But 3.6 million take a day and a half, and by then the point is
5 percent further out. A ship on a screen that's never switched off would grow.

So `move` keeps the ship as it was drawn, and one number, the angle. Each picture turns the **original** by the whole angle:

<<< @/code/projects/gfx/steps/06-adding-angles/src/main.zig#move

The tests check the sum of angles for 576 pairs, against `pointAt`, which knows nothing about `turned`:

<<< @/code/projects/gfx/steps/06-adding-angles/src/turn.zig#test

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/06-adding-angles/src/turn.zig [turn.zig]
<<< @/code/projects/gfx/steps/06-adding-angles/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/06-adding-angles/src/wave.zig [wave.zig]
<<< @/code/projects/gfx/steps/06-adding-angles/src/canvas.zig [canvas.zig]
<<< @/code/projects/gfx/steps/06-adding-angles/src/direction.zig [direction.zig]
<<< @/code/projects/gfx/steps/06-adding-angles/src/circle.zig [circle.zig]
<<< @/code/projects/gfx/steps/06-adding-angles/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/06-adding-angles/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/06-adding-angles/build.zig [build.zig]
<<< @/code/projects/gfx/steps/06-adding-angles/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/angles/06-adding-angles) Quizzes on what you just read, a snippet to predict, a bug to
fix, and this step to build yourself.
:::
