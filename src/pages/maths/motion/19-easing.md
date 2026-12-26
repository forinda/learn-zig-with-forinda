---
title: "Easing"
description: "From A to B so that it feels right: mixing two values, curves that bend time, following a goal that moves, and bent paths from three points."
group: "Motion"
order: 3
step: 19-easing
---

# Easing

A menu slides in from the left. It starts at full speed, crosses the screen and stops dead. It works, but it feels like a machine from the 1980s.

Real things don't move like that. A drawer starts slowly, and it's braked at the end. In this step there's no pull and no speed. You know where something starts, where it ends and how long it takes, and you decide how it feels on the way.

## Part of the way

First, the plain version. How do you get from 10 to 30? At the start you're at 10, at the end at 30, and halfway at 20. With $t$ for the part of the time that has passed, from 0 to 1:

$$
\text{mix} = a + (b - a) \times t
$$

$b - a$ is the whole way, and you take part $t$ of it. For a quarter of the time: 10 + 20 × 0.25 = 15.

This little sum is everywhere in graphics. It's usually called **lerp**, short for *linear interpolation*. It works for places, sizes, colours, loudness, for anything made of numbers.

## Bending time

To make it feel different, don't change the mix. Change the **time** you give it. A curve takes $t$ and gives back another number. It only has to keep the ends: 0 stays 0, and 1 stays 1.

Take $t \times t \times t$. After half of the time that's 0.125, so you've only done an eighth of the way. It starts slowly and has to hurry at the end.

<play-ease />

- **Gentle start** is $t^3$. Good for things that leave.
- **Gentle end** is the same, turned round: $1 - (1 - t)^3$. Good for things that arrive. If you only ever use one, use this: it reacts at once, and it stops softly.
- **Smooth** is $t^2 \times (3 - 2t)$. It's gentle at both ends, for things that go from one place to another on the screen.
- **Overshoot** goes a little too far and comes back. It looks lively, so use it rarely.

Let's do smooth by hand, for a quarter of the time: $0.25^2 \times (3 - 0.5) = 0.0625 \times 2.5 \approx 0.16$. So it's a bit behind. At half of the time, it's exactly halfway: $0.25 \times 2 = 0.5$.

Why does smooth stand still at both ends? Its **speed** is $6t \times (1 - t)$, and that's 0 when $t$ is 0 and also when it's 1. If you know derivatives, check it.

## A goal that moves

Easing needs a start, an end and a duration. But a camera that follows a player has none of that: the goal moves all the time.

There's a famous line for it. Each frame, go a tenth of the way that's left:

$$
\text{here} = \text{mix}(\text{here}, \text{goal}, 0.1)
$$

It's quick when it's far away and soft when it gets close. It's lovely, and it has the bug from [Speed and acceleration](/maths/motion/17-speed-and-acceleration): with twice as many frames a second, it's nearly twice as fast.

::: warning A tenth of what?
Say it with seconds instead: "half of what's left is gone after 0.2 seconds". After 0.4 seconds a quarter is left, after 0.6 an eighth. So after some seconds, what's left is

$$
\left(\frac{1}{2}\right)^{\text{seconds} / 0.2}
$$

and the part you go in one frame is 1 minus that. Now it's the same at every frame rate, and 0.2 is a number you can feel.
:::

## Bent paths

You can also mix points, and that's a straight line from A to B. For a bend, add a third point, the **handle**, and mix twice:

1. Mix from A to the handle, and mix from the handle to B, both with the same $t$.
2. Mix between those two results, with the same $t$ again.

<play-bend />

That's a **Bézier curve**. The path leaves A towards the handle and reaches B coming from the handle, but it never touches the handle itself. With two handles you have the curves that draw the letters you're reading now.

::: tip Try it
A menu goes from -200 to 0 in half a second, with a gentle end. Where is it after 0.1 seconds? Then look at the bend: where's the ball at $t$ = 0.5, if the handle is at 2, 6 and the path goes from 0, 0 to 8, 0?
:::

## In the project

Mixing, for a number and for a point:

<<< @/code/projects/gfx/steps/19-easing/src/ease.zig#mix

The curves are one `enum` with one function, so a menu can keep its curve as a setting:

<<< @/code/projects/gfx/steps/19-easing/src/ease.zig#curves

For a goal that moves, and for bent paths:

<<< @/code/projects/gfx/steps/19-easing/src/ease.zig#approach

<<< @/code/projects/gfx/steps/19-easing/src/ease.zig#bend

The program prints the way at five moments and draws three of the curves, with time across, and a bent path:

```text
$ zig build run
time             0   0.25    0.5   0.75      1
even          0.00   0.25   0.50   0.75   1.00
gentle_start  0.00   0.02   0.13   0.42   1.00
gentle_end    0.00   0.58   0.88   0.98   1.00
smooth        0.00   0.16   0.50   0.84   1.00
overshoot     0.00   0.82   1.09   1.06   1.00

gentle_end               smooth                   overshoot                a bent path
                                                            *******
              ********                     ****          ***       *****          oooooo
          ****                           ***            **                      oo     oo
       ***                             **              *                       oo        oo
      **                             ***              *                       oo           o
    **                             ***               *                        o             o
   **                            ***                **                       oo              o
  **                            **                  *                        o                oo
 **                          ***                   *                        o                  o
 *                        ****                     *                        o                   o
```

With `move`, five balls race to and fro. They start together and arrive together, and still no two of them feel the same:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/19-easing/src/main.zig#move

<<< @/code/projects/gfx/steps/19-easing/src/ease.zig#test

The bars in your terminal dashboard will grow with `approach`, because their goal changes whenever new numbers come in.

`ease.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/19-easing`.

::: code-group
<<< @/code/projects/gfx/steps/19-easing/src/ease.zig [ease.zig]
<<< @/code/projects/gfx/steps/19-easing/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/motion/19-easing) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
