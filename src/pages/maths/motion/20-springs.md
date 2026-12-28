---
title: "Springs"
description: "A pull towards the goal and something that brakes: two numbers for motion that wobbles, creeps or settles just right, and that never minds when the goal changes."
group: "Motion"
order: 4
step: 20-springs
---

# Springs

A panel slides open with a lovely [easing](/maths/motion/19-easing) curve. Halfway there, the user closes it again. What now? The curve was made for one start, one end and one duration. Start a new one, and the panel stops dead for a moment and
then goes back. You see a jerk.

A spring has no such trouble. It has no curve and no duration. It only knows where it is, how fast it is, and where it wants to go.

## Two forces

Hang a weight on a spring and pull it down. Two things act on it:

**The spring pulls it back.** The further away it is, the harder it pulls. Twice as far, twice as hard. How hard is a number, the **stiffness**.

**Something brakes it.** Air, oil, rubbing. The faster it goes, the harder it's braked. That's the second number, the **braking**, also called *damping*.

$$
\text{pull} = \text{stiffness} \times (\text{goal} - \text{place}) - \text{braking} \times \text{speed}
$$

The minus is there because the braking is always against the movement.

And then you do what you already know from [Speed and acceleration](/maths/motion/17-speed-and-acceleration): the pull changes the speed, and the speed changes the place.

## Two steps by hand

The spring is at 0 and stands still, and the goal is 1. The stiffness is 100, the braking 20, and a step is 0.01 seconds:

$$
\begin{aligned}
\text{pull} &= 100 \times (1 - 0) - 20 \times 0 = 100 \\
\text{speed} &= 0 + 100 \times 0.01 = 1 \\
\text{place} &= 0 + 1 \times 0.01 = 0.01
\end{aligned}
$$

In the next step it has nearly the same way to go, but now it's moving, so the braking has something to do:

$$
\begin{aligned}
\text{pull} &= 100 \times 0.99 - 20 \times 1 = 79 \\
\text{speed} &= 1 + 79 \times 0.01 = 1.79
\end{aligned}
$$

It's still getting faster, but not by as much as before.

## Wobble, creep, or just right

<play-spring />

- **Too little braking**: it arrives too fast, shoots past, comes back, and wobbles for a long time.
- **Too much braking**: it never goes past, but it creeps like a spoon through honey.
- **Just right** is the point between them, the least braking that never goes past. It's called **critical damping**.

You don't have to search for that point. For a stiffness $k$ it's

$$
\text{braking} = 2 \times \sqrt{k}
$$

Where that comes from: a spring settles in one of two ways, wobbling or creeping, and critical damping is the single
braking where the two meet. Write the motion out and they meet exactly when $\text{braking}^2 = 4k$, which is the
line above.

It assumes the mass is 1, and that is what `advance` does - `pull` goes straight onto the speed, with nothing
dividing it. For a real mass $m$ the number would be $2\sqrt{km}$.

For 100 that's 2 × 10 = 20. So really you only choose **one** number, the stiffness: how quick it should be. Then you work out the braking. For a bit of life in it, take a little less, about 0.7 times as much. It goes past by a few percent and
comes back, and that looks very natural.

::: warning Long steps make it explode
A stiff spring needs short steps. If a step is too long, the spring shoots so far past the goal that it's further away than before. Then it pulls even harder, and after a few steps the numbers are in the millions. You've probably seen
it in a game, when something suddenly shakes and flies out of the world. The [equal steps](/maths/motion/17-speed-and-acceleration) from before protect you, as long as the stiffness isn't huge.
:::

## When to use what?

| | Easing | Spring |
| --- | --- | --- |
| You choose | how long, and which curve | how stiff, and how much braking |
| The end | exactly on time | when it has settled |
| The goal changes | a jerk, or extra work | nothing special |
| Good for | a planned film | cameras, menus, whatever follows the user |

::: tip Try it
A camera should follow the player with a stiffness of 64. Which braking is just right? And with the braking from the example, 20, would it wobble or creep?
:::

## In the project

A spring is four numbers, and `advance` is the two forces:

<<< @/code/projects/gfx/steps/20-springs/src/spring.zig#spring

There's no start and no duration. The goal isn't even stored. You say it again in each step, and so it may be another one each time.

To compare different braking, a `Flight` goes from 0 to 1 and writes down two things: how far past the goal it gets, and when it stays within a hundredth of it.

<<< @/code/projects/gfx/steps/20-springs/src/spring.zig#flight

```text
$ zig build run
stiffness 100, just right: 20

braking   past the goal   settled after
      2            73 %          4.46 s
      6            37 %          1.41 s
     14             4 %          0.64 s
     20             0 %          0.70 s
     40             0 %          1.77 s
     80             0 %          3.66 s

braking 4                braking 20               braking 60

      ***
     *  **
    **    *        ****
- - * - - **- - -***- -  - - - - -**************  - - - - - - - - - - - -
   *        ** ***             ****                                 *****
   *         ***             ***                              *******
  **                        **                           *****
  *                        **                         ****
 **                       **                       ****
**                       **                       **
```

Look at the table. With 14 it settles even a bit sooner than with 20, because it's allowed to go 4 % too far. "Just right" is only the best for something that must **not** go past, like a door in front of a wall.

With `move`, three springs chase the same goal. Once in each round, the goal changes its mind while they're on their way:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/20-springs/src/main.zig#move

Nothing in the code looks after that. They slow down, turn round and go to the new goal, without a jerk, because the speed is never set. It's only ever changed.

<<< @/code/projects/gfx/steps/20-springs/src/spring.zig#test

`spring.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/20-springs`.

::: code-group
<<< @/code/projects/gfx/steps/20-springs/src/spring.zig [spring.zig]
<<< @/code/projects/gfx/steps/20-springs/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/motion/20-springs) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
