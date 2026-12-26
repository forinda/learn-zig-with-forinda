---
title: "Speed and acceleration"
description: "How things fall, jump and fly: speed changes the place, and acceleration changes the speed. How to design a jump, and why it mustn't depend on the frame rate."
group: "Motion"
order: 1
step: 17-speed-and-acceleration
---

# Speed and acceleration

Until now you told every drawing where to be. A game doesn't work like that. The player presses a key, and nobody knows in advance where the ball will be in three seconds.

So a game does something else. It knows where the ball is **now**, and works out where it is **a moment later**. Then again, and again.

## Speed changes the place

**Speed** says how much the place changes each second. A ball at 2 with a speed of 3 is at 5 after one second, and at 3.5 after half a second:

$$
\text{place} + \text{speed} \times \text{seconds} = 2 + 3 \times 0.5 = 3.5
$$

In a drawing, the place is a point and the speed is an [arrow](/maths/vectors/07-points-and-arrows). It's the same sum, once across and once up.

## Acceleration changes the speed

Let go of a ball and it doesn't fall at one speed. It gets faster and faster. **Acceleration** says how much the *speed* changes each second.

On earth, everything that falls gets about 10 metres a second faster, each second:

| Seconds | Speed | Fallen |
| --- | --- | --- |
| 0 | 0 | 0 |
| 1 | 10 | 5 |
| 2 | 20 | 20 |
| 3 | 30 | 45 |

Why has it fallen 5 metres after the first second, and not 10? Because it wasn't that fast all the time. It started at 0 and ended at 10, so on average it was 5.

So there's a chain: acceleration changes the speed, and speed changes the place. If you know calculus, you've met it: speed is the **derivative** of the place, and acceleration is the derivative of the speed. If you
don't, "how much it changes each second" is all it means.

## One step

A frame is a short piece of time. In each one, do the two sums, one after the other:

$$
\begin{aligned}
\text{speed} &= \text{speed} + \text{acceleration} \times \text{seconds} \\
\text{place} &= \text{place} + \text{speed} \times \text{seconds}
\end{aligned}
$$

That's how most games move nearly everything. For a jump, you give the ball a speed upwards once, and the pull downwards does the rest. It slows the ball down, stops it at the top and brings it back.

## Designing a jump

But which numbers do you take? "A pull of 37.5 and a speed of 15" tells nobody anything. What you know is how the jump should *feel*: 3 high, and 0.4 seconds to the top.

At the top, the ball stands still for a moment. So on the way up its speed goes evenly from the start speed to 0, and on average it's half the start speed. That's enough to find both numbers:

$$
\begin{aligned}
\text{height} = \frac{\text{speed}}{2} \times \text{seconds} \quad &\text{so} \quad \text{speed} = \frac{2 \times 3}{0.4} = 15 \\
\text{all of it is gone after 0.4 s} \quad &\text{so} \quad \text{pull} = \frac{15}{0.4} = 37.5
\end{aligned}
$$

<play-jump />

37.5 is nearly four times the pull on earth. Most games do that, because a real jump would feel like floating.

## The frame rate trap

If you leave out the "× seconds" and move the ball a bit **each frame**, it works perfectly on your computer. On a screen with 144 frames a second, the whole game runs more than twice as fast. That has happened to
real games.

With "× seconds", the speed is right everywhere. But look at the figure at 5 or 10 frames a second: the jump isn't quite as high. The speed changes all the time, and we only look at it once each frame. The longer the frame, the
more we miss. On a slow computer, a player can't reach a platform that others reach easily.

::: warning Equal steps
The cure is simple: cut time into **equal steps**, the same on every computer, and do as many as fit into the frame. A short frame does one or two, a long frame does ten. What's left over waits for the next frame.
:::

Then every computer does the same sums in the same order, and the jump is the same everywhere.

::: tip Try it
A jump should be 2 high and take 0.5 seconds to the top. Work out the speed and the pull. Then double the height, but leave the pull as it is. How much faster does the ball have to start, and how much longer is it in the air?
:::

## In the project

A body is a place and a speed, and `advance` is the two sums from above:

<<< @/code/projects/gfx/steps/17-speed-and-acceleration/src/motion.zig#body

The jump is described the way you'd say it, and the two numbers are worked out:

<<< @/code/projects/gfx/steps/17-speed-and-acceleration/src/motion.zig#jump

And the clock cuts the time into equal steps:

<<< @/code/projects/gfx/steps/17-speed-and-acceleration/src/motion.zig#clock

Two things in it are easy to miss. The first is `@min`: if you close your laptop for a minute, that shouldn't cost thousands of steps when you open it again. The second is the 128. A float can't hold 1/120 exactly, just as you can't write 1/3 with
decimals. My first version had 120, and a quarter of a second gave 29 steps where it should have been 30. Halves of halves are always exact, and 128 is a power of two.

The program does the same jump at four frame rates, in three ways:

```text
$ zig build run
pull 37.5, speed at the start 15.0

frames   each frame     with seconds   equal steps
    20   2.88 in 2.40s   2.63 in 0.80s   2.94 in 0.80s
    30   2.88 in 1.60s   2.75 in 0.80s   2.94 in 0.80s
    60   2.88 in 0.80s   2.88 in 0.80s   2.94 in 0.80s
   144   2.88 in 0.33s   2.95 in 0.80s   2.94 in 0.80s
```

- **Each frame**: the height is always the same, but at 20 frames a second the jump takes 2.4 seconds, and at 144 it takes 0.33.
- **With seconds**: the time is right, but the height depends on the computer.
- **Equal steps**: the same everywhere. It's 2.94 and not 3, as a step has a length too. But it's the same 2.94 for every player.

With `move`, a ball jumps to and fro. It measures how long each frame really took:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/17-speed-and-acceleration/src/main.zig#move

<<< @/code/projects/gfx/steps/17-speed-and-acceleration/src/motion.zig#test

Why is the speed changed first, and then the place? The other way round looks just as good, and for a jump it nearly is. For a planet it's a disaster. That's the next step.

`motion.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/17-speed-and-acceleration`.

::: code-group
<<< @/code/projects/gfx/steps/17-speed-and-acceleration/src/motion.zig [motion.zig]
<<< @/code/projects/gfx/steps/17-speed-and-acceleration/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/motion/17-speed-and-acceleration) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
