---
title: "Steps in time"
description: "Two lines of code in the other order, and a planet flies off into space. Why small errors add up in one way and cancel in the other, and how to test that something stays true."
group: "Motion"
order: 2
step: 18-steps-in-time
---

# Steps in time

In the last step you changed the speed first and the place second. Does that matter? They're only two lines.

For a jump, you'd hardly see it. So let's take something that never lands: a planet that goes round and round. If each round has a tiny error, you'll see what a thousand of them do.

## A planet is falling

What keeps a planet on its path? Nothing holds it. The sun pulls it, and it **falls** towards the sun all the time. But it's also fast, sideways. By the time it has fallen a little, it has moved on, and the sun is in another direction. It falls *around* the sun.

So we need the same things as for a ball: a place, a speed and a pull. Only the pull is new. It always points at the sun, and it gets weaker with the distance. Twice as far away, it's four times weaker:

$$
\text{pull} = \frac{64}{\text{distance}^2}
$$

The 64 says how heavy our sun is. We start 4 away from it, so the pull there is 64 / 16 = 4.

For a circle, the start speed has to be just right. Too slow and the planet falls inwards, too fast and it swings out. The rule is that speed² / distance must be the same as the pull. With a speed of 4, that's
16 / 4 = 4. It fits.

## One step by hand

The planet is at (4, 0) with a speed of (0, 4), and the pull is (-4, 0). Now one step of half a second. That's far too long for a real game, but you can see what happens.

**Place first.** It moves with the speed it has, and only then does the speed change:

$$
\begin{aligned}
\text{place} &= (4, 0) + (0, 4) \times 0.5 = (4, 2) \\
\text{speed} &= (0, 4) + (-4, 0) \times 0.5 = (-2, 4)
\end{aligned}
$$

**Speed first.** The pull changes the speed, and it already moves with the new one:

$$
\begin{aligned}
\text{speed} &= (0, 4) + (-4, 0) \times 0.5 = (-2, 4) \\
\text{place} &= (4, 0) + (-2, 4) \times 0.5 = (3, 2)
\end{aligned}
$$

How far from the sun is it now? It should be 4. The first is $\sqrt{16 + 4} \approx 4.47$ away, and the second $\sqrt{9 + 4} \approx 3.61$. Both are wrong, by about the same amount. So why is one of them better?

<play-orbit />

## Errors that add up

**Place first** walks along the old direction. On a circle, that's straight ahead, off the curve and to the **outside**. In the next step it's the same, and in the one after that. Every error points outwards, so they add up. The
planet gets further and further away, and nothing brings it back.

**Speed first** is wrong as well, but not always to the same side. A bit too near here, a bit too far there, and after a round it has nearly evened out.

It costs nothing. It's the same two lines in the other order. The first way is called **Euler's method**, after the same Euler as in [Turning in 3D](/maths/transforms/16-turning-in-3d). The second is called **semi-implicit Euler**, and most
games use it.

::: warning Smaller steps only put it off
With ten times as many steps, each error is a hundred times smaller, but there are ten times as many. In the end you're ten times better, and the planet still leaves. You've bought time, not a cure.
:::

## What should stay the same?

You can't check a planet's path by looking at one place. You don't know where it should be. But you know something that should always be true: on this path, the distance stays 4.

That's a very useful way to test. Look for something that **must not change**, and check it after a long time. In [Turning in 3D](/maths/transforms/16-turning-in-3d) it was the length. Here it's the distance, and for a swing or a bouncing ball it can be how
high it gets.

::: tip Try it
Do a second step by hand from both places, with the same 0.5 seconds. Take the pull as 4, always towards the sun, to keep it simple. Which one is nearer to 4 now?
:::

## In the project

The sun's pull is an [arrow](/maths/vectors/07-points-and-arrows) from the planet to the sun, with the right length. Dividing by the distance makes it 1 long, and the strength does the rest:

<<< @/code/projects/gfx/steps/18-steps-in-time/src/orbit.zig#pull

The two ways are the same two lines. For `speed_first`, `Body.advance` from the last step does it already:

<<< @/code/projects/gfx/steps/18-steps-in-time/src/orbit.zig#ways

Look at `pulled`: it's worked out **before** anything moves. If you ask for the pull between the two lines, you've made a third way without noticing.

The program lets both planets fly for a hundred years, with a hundred steps each:

```text
$ zig build run
The furthest from the sun, starting at 4

years   place first   speed first
    1          6.87          4.13
    2          7.07          4.13
    5         10.06          4.13
   10         12.90          4.13
  100         34.36          4.13

Three years:
  ...              ....
  .   .............   ...            .......
    ...           ..    .         ....      ...
   ..               .            ..           ..
  ..                 .          ..             ..
  .                  .          .               .
  .                             .               .
  .                             ..            ..
  .                               ...       ...
   .                    .           .........
    ..                ...
```

After one year the left planet has been nearly 7 away, and it should be 4. The right one has never been further than 4.13 in a hundred years.

With `move` you see them side by side:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/18-steps-in-time/src/main.zig#move

The tests are the hand-worked step from above, and then the long flights:

<<< @/code/projects/gfx/steps/18-steps-in-time/src/orbit.zig#test

There are better ways still. They look at the pull several times in each step, and people who send real spacecraft use them. The most famous is called *Runge-Kutta*. For games, two lines in the right order are nearly always enough.

`orbit.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/18-steps-in-time`.

::: code-group
<<< @/code/projects/gfx/steps/18-steps-in-time/src/orbit.zig [orbit.zig]
<<< @/code/projects/gfx/steps/18-steps-in-time/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/motion/18-steps-in-time) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
