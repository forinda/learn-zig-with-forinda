---
title: "Bounce and chase"
description: "Balls that lose a little at each bounce and come to rest, a hunter that can only turn so fast, where you're safe from it, and aiming at something that moves."
group: "Motion"
order: 6
step: 22-bounce-and-chase
---

# Bounce and chase

You have everything now for a small game: things that fall, hit and follow. Two things still feel wrong. Your ball bounces forever, and your enemy turns on the spot like a compass needle.

Both are fixed with one number each. And that number decides how the whole game feels.

## A bounce that costs something

In [Did it hit?](/maths/vectors/11-did-it-hit) you took the part of the speed that goes **into** the surface, and turned it round. The part along the surface stayed as it was.

A real ball doesn't come back as fast as it came. It keeps only a part, say 0.8 of it. So, with $\text{out}$ for the arrow of length 1 that points out of the surface:

$$
\text{speed} - (1 + \text{keep}) \times (\text{speed} \cdot \text{out}) \times \text{out}
$$

Why 1 + keep? With the 1 you take away the speed into the surface, and the ball would just slide along. With the rest you give some of it back, the other way.

Take a speed of (3, -4) on flat ground, and keep 0.5. Into the ground go 4. Taking away 4 leaves (3, 0), and giving back half makes (3, 2).

<play-bounce />

How high does it get? To jump twice as high, you don't need twice the speed. The height goes with the speed **times itself**. So a ball that keeps 0.8 of its speed gets to 0.8 × 0.8 = 0.64 of its height, each time.

::: warning It never stops by itself
0.64 of something is never 0. The hops get smaller and smaller, and there are more and more of them. You see it in games as a ball or a box that trembles on the floor. So decide that something slow enough **lies still**, and set its speed to 0.
:::

## A hunter that can't turn on the spot

An enemy that always runs straight at you is dull, and there's no way to escape. Let it turn only a little in each step, and it comes alive. It swings round, misses you, and comes back.

You have both parts already, from [Which way?](/maths/angles/04-which-way): the angle to the target, and the short way to turn there. New is only that the turn has a limit:

1. How far would it have to turn to look at the target?
2. Turn that far, but not more than it can in this step.
3. Go forward in the direction it looks now.

<play-chase />

## Where you're safe

If the hunter turns as hard as it can, all the time, it goes in a **circle**. How large is it? In one second it runs along the circle by its speed, and turns by its agility. From [Radians](/maths/angles/02-radians) you know that the length along a circle is the angle
times the radius. So

$$
\text{radius} = \frac{\text{speed}}{\text{agility}}
$$

With a speed of 4 and a turn of 1.5 radians a second, that's 4 / 1.5 ≈ 2.67.

In that circle beside the hunter, you're safe. It runs round you and can't get in. That's why you should run **towards** a charging bull and then step to the side. And as the game's author, you know how to help the player: a *faster* hunter has a larger circle.

## Aim where it will be

If the target moves, looking straight at it is always a little late. It's better to aim at where it will be when you get there. How long will you need? About the distance divided by your speed:

$$
\text{aim} = \text{target} + \text{its speed} \times \frac{\text{distance}}{\text{your speed}}
$$

It isn't exact, because the way there gets longer or shorter while the target moves. But you ask again in each step, and so it corrects itself.

::: tip Try it
A ball is dropped from 2 metres and keeps 0.7 of its speed. How high are the first two bounces? And a hunter with a speed of 6 should have a tightest circle of 2: how far must it be able to turn in a second?
:::

## In the project

The bounce is the one from [Did it hit?](/maths/vectors/11-did-it-hit), with `keep` in it. With `keep` = 1 it's exactly the old one:

<<< @/code/projects/gfx/steps/22-bounce-and-chase/src/bounce.zig#rebound

A ball that falls uses it, and it's put to rest when it's slow:

<<< @/code/projects/gfx/steps/22-bounce-and-chase/src/bounce.zig#fall

The line `ball.at.y = ground` matters too. The ball is a bit *below* the ground when we notice it. Without that line it might still be below in the next step, and get stuck.

The hunter is three lines, and the second one is what makes it interesting:

<<< @/code/projects/gfx/steps/22-bounce-and-chase/src/chase.zig#hunter

<<< @/code/projects/gfx/steps/22-bounce-and-chase/src/chase.zig#lead

The program drops a ball from 8 above the ground, and lets two hunters loose on the same target:

```text
$ zig build run
bounce  height
     1    4.47
     2    2.46
     3    1.35
     4    0.75
     5    0.41

a ball comes to rest     turns 6 a second         turns 1.5 a second

oo                                                        .......
 o                                                      ...     ...
 oo                                                     .         .
  o                                 X                   .    X    .
  oo ooo                            ..                  ..       ..
   ooo oo                           ..                   .........
   oo   ooooo                       .                        .
   oo   oo  oooooo
   oo    o  oo oooooooo
```

The ball keeps 0.75 of its speed, so each height should be 0.75 × 0.75 ≈ 0.56 of the one before. The first is 4.47, and 8 × 0.5625 is 4.5.

The hunter in the middle turns quickly and is there after a moment. The last one is just as fast, but the target is inside its circle. It'll run round it forever.

To see the bouncing itself, drop three balls side by side. They keep 0.85, 0.7 and 0.5 of their speed, and every 6 seconds they're dropped again:

```sh
zig build run -- bounce   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/22-bounce-and-chase/src/main.zig#drop

With `move`, a hunter chases bouncing balls. It aims ahead, and whenever it has one, the next one is thrown in from the other side:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/22-bounce-and-chase/src/main.zig#move

<<< @/code/projects/gfx/steps/22-bounce-and-chase/src/bounce.zig#test

<<< @/code/projects/gfx/steps/22-bounce-and-chase/src/chase.zig#test

That's the end of Motion. Things fall, fly, ease, swing, drive, bounce and hunt, and every one of them is a few lines. Next comes **colour**.

`bounce.zig` and `chase.zig` are new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/22-bounce-and-chase`.

::: code-group
<<< @/code/projects/gfx/steps/22-bounce-and-chase/src/bounce.zig [bounce.zig]
<<< @/code/projects/gfx/steps/22-bounce-and-chase/src/chase.zig [chase.zig]
<<< @/code/projects/gfx/steps/22-bounce-and-chase/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/motion/22-bounce-and-chase) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
