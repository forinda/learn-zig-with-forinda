---
title: "Waves"
description: "Sine in time: the height, rate and start of a wave, pulsing between two values, changing speed without a jump, and a sea that moves in the terminal."
group: "Angles"
order: 5
step: 05-waves
---

# Waves

A coin floats and bobs over the road. A warning light fades in and out. A flag ripples, a camera shakes, a tired rider
sways. None of these need an artist who draws every frame. They need a sine, and a clock.

## Let the angle be the time

On the [sine page](/maths/angles/03-sine-and-cosine) a point went round a circle, and its height went up and down
smoothly. Let it go round by itself, and use only the height:

$$
y = \sin(2 \pi t) \qquad t \text{ in seconds}
$$

2π is one whole turn, so after 1 second the point has been round once, and the height is back where it was. You need to
choose just three things to make any wave of this kind:

$$
y = \text{height} \times \sin(2 \pi \times \text{rate} \times t + \text{start})
$$

- **Height** (its *amplitude*): how far it goes above and below the middle.
- **Rate** (its *frequency*): how many times a second it goes up and down and back. One wave lasts `1 / rate`
  seconds, its *period*: a rate of 0.5 takes 2 seconds, and a rate of 4 takes a quarter of a second.
- **Start** (its *phase*): how far into the wave it already is at 0 seconds, as an angle. A quarter turn starts it at the
  top, and that is exactly the cosine.

<play-wave />

In Zig the three are a struct, and the time is what you ask it with:

<<< @/code/projects/gfx/steps/05-waves/src/wave.zig#wave

`at` doesn't remember anything. The same time always gives the same height, whether the game runs at 30 frames a second or at
144, and you can ask for a moment in the past or in the future.

## Pulsing between two values

A light doesn't go from -1 to 1. It goes from, say, 20 to 100 percent. Shift and stretch the sine: adding 1 makes it 0
to 2, halving makes it 0 to 1, and then it's a part of the way from low to high.

<<< @/code/projects/gfx/steps/05-waves/src/wave.zig#between

For a sine of 0, the middle, that's 20 + 80 × 1 / 2 = 60 percent. It works for anything that is a number: brightness, size, the
width of a bar, the loudness of a sound.

## Many things, one wave

Ten coins with the same wave jump up and down as one, like soldiers. Give each a slightly different **start**, and a ripple
runs through the row. No coin moves sideways. Each only goes up and down, a little later than its neighbour, and your eye
sees a wave travel.

That's how water, flags and crowds in a stadium work. If the start gets smaller to the right, each place does what the place
to its left did a moment ago, so the wave runs to the right.

Waves can be added too. A slow, high one and a quick, low one together look less mechanical than either alone:

$$
y = 2 \sin(2 \pi \times 0.3 \times t) + 0.5 \sin(2 \pi \times 1.1 \times t)
$$

::: warning Changing the rate in the middle
A heart beats faster when danger comes, so you raise `rate` from 1 to 1.5 after 10.5 seconds. The light jumps. The old
wave had gone round 10.5 times, and was in the middle. The new one says it has gone round 15.75 times, and is at the bottom.

If the rate can change, keep the angle yourself, and add to it in each frame: `angle += 2π × rate × frame_seconds`. Then a new
rate only changes how fast it goes on from where it is.
:::

::: tip Try it
A gate opens and closes once every 5 seconds, and it must be fully open at 0 seconds. It moves between 0 and 90 degrees. What
are the rate and the start, and what are `low` and `high`?
:::

## In the project

The program prints a wave with a height of 2 that takes 2 seconds, the same wave a quarter turn ahead, and a light that
pulses between 20 and 100 percent:

<<< @/code/projects/gfx/steps/05-waves/src/main.zig#table

Then it draws a sea. Every column of the picture has the same wave with a start of its own. The `O` is a float, and it's one of
the columns:

<<< @/code/projects/gfx/steps/05-waves/src/main.zig#picture

```text
$ zig build run
seconds    bob  ahead  light
   0.00   0.00   2.00    60%
   0.25   1.41   1.41    88%
   0.50   2.00   0.00   100%
   1.00   0.00  -2.00    60%
   1.50  -2.00   0.00    20%
   2.00   0.00   2.00    60%
   2.50   2.00   0.00   100%



      ~~~             ~
     ~   ~           ~
    ~     ~         ~
   ~       O       ~
  ~         ~     ~
 ~           ~   ~
~             ~~~


```

`picture` takes the time and gives the whole sea at that moment. So a film is only that function again and again, with a
later time. This sea is the same again after 2 seconds, so 60 pictures are enough, and the film goes round and round. After each picture, two [escape codes](/guide/terminal-game/35-escape-codes) move the cursor back up and clear
what's below, and the next picture goes in the same place:

<<< @/code/projects/gfx/steps/05-waves/src/main.zig#move

```sh
zig build run -- move
```

Press Ctrl+C to stop it. Follow the `O` with your eyes. The sea runs to the right, and the float stays where it is, going up and down.

This is all an animation is: work out the picture for a time, show it, wait a little, repeat. A game that also reads keys and
moves things by rules needs a more careful clock, which is [The game loop](/guide/terminal-game/37-the-game-loop).

<<< @/code/projects/gfx/steps/05-waves/src/wave.zig#test

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/05-waves/src/wave.zig [wave.zig]
<<< @/code/projects/gfx/steps/05-waves/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/05-waves/src/canvas.zig [canvas.zig]
<<< @/code/projects/gfx/steps/05-waves/src/direction.zig [direction.zig]
<<< @/code/projects/gfx/steps/05-waves/src/circle.zig [circle.zig]
<<< @/code/projects/gfx/steps/05-waves/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/05-waves/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/05-waves/build.zig [build.zig]
<<< @/code/projects/gfx/steps/05-waves/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/angles/05-waves) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
