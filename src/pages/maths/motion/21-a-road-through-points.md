---
title: "A road through points"
description: "Many bent pieces joined into one smooth road through points you choose, and how to drive along it at an even speed."
group: "Motion"
order: 5
step: 21-a-road-through-points
---

# A road through points

You're building a racing game, and you want to draw the track by clicking on a map. Click, click, click: six points. The computer should make a smooth road that goes through all of them.

With straight lines between the points you'd get a track with corners. A car would jerk round at each one. And the bent path from [Easing](/maths/motion/19-easing) goes through its two ends, but it only comes near its handle. So how do you get through **every** point?

## No corner where two pieces meet

Make one bent piece from each point to the next. Every piece starts and ends exactly at a point, so the road goes through all of them.

A corner appears when one piece arrives in one direction and the next leaves in another. So we need one thing: at each point, both pieces must have **the same direction**.

Which direction? There's a simple and good answer. Stand at a point and look at its two neighbours. Go the way that leads **from the one before to the one after**:

$$
\text{direction} = \frac{\text{after} - \text{before}}{2}
$$

Say the points are at (0, 0), (2, 4) and (6, 2). At the middle one, the direction is ((6, 2) - (0, 0)) / 2 = (3, 1). The road passes through (2, 4) heading to the right and slightly up.

This kind of road is called a **Catmull-Rom spline**, after the two people who found it. One of them, Edwin Catmull, went on to start Pixar.

## Two handles

One handle isn't enough now, because each piece has to leave in one direction and arrive in another. So we take two:

- The first is a third of the direction **after** the start.
- The second is a third of the direction **before** the end.

And then it's one more round of mixing. With three points you mixed twice, and with four you mix three times. In code it's one line: bend along the first three, bend along the last three, and mix the two results.

<play-road />

Move the orange point. Only the road near it changes, two pieces on each side. That's handy when you draw a track: you can fix one bend without spoiling the rest.

## An even speed

Look at the dots. They're at equal **times**, and still they're close together here and far apart there. A car that drives like that rushes along the long pieces and crawls through the short ones. Each piece takes the same time, however long it is.

What we want is the place after so many **metres**. There's no formula for that, not even for such a simple curve. So we do what you'd do with a real road: **measure** it.

1. Walk along the road in many small steps, and write down how far you've come at each one.
2. To find the place after 20 metres, look in the list for the two marks around 20.
3. Go the right part of the way between them.

::: tip Try it
The list says 18.6 at mark 40 and 20.2 at mark 41. Where are the 20 metres? Which part of the way from 40 to 41 is that?
:::

The list is sorted, because the way only ever gets longer. So the computer doesn't have to read all of it. It looks in the middle, throws away half, looks in the middle of the rest, and so on. With 512 marks, that's only 9 or 10 looks.

## In the project

The points are in one list, and `at` finds the two that are around `t`. The `%` makes the road closed: after the last point comes the first.

<<< @/code/projects/gfx/steps/21-a-road-through-points/src/road.zig#road

The measuring is a `Ruler`. It's made once, and then you can ask it as often as you like:

<<< @/code/projects/gfx/steps/21-a-road-through-points/src/road.zig#ruler

`std.sort.lowerBound` is the search that halves the list. Zig has it already.

Six points are the whole track:

<<< @/code/projects/gfx/steps/21-a-road-through-points/src/main.zig#points

```text
$ zig build run
the road is 35.9 long

the road                 24 equal times           24 equal ways

                  5                        o
   2.....3.     ....        oo o oo       o          o  o  o      o o
  ..      .    ..  ..              o        o               o         o
 ..       ..  ..    .      o       o    o           o            o    o
 .         . ..     ..    o         o o       o    o         o  o
 .         .4.       .               o                        o        o
 .                   .    o                   o    o                   o
 .1..               ..     o                        o
     ...............6          o    o    o   o         o  o  o  o  o  o
```

In the middle picture there's a dot after each of 24 equal times. In the last one, the road is cut into 24 equally long parts.

With `move`, a car drives round. It looks a little ahead, and turns that way:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/21-a-road-through-points/src/main.zig#move

The arrow is the one from [Which way?](/maths/angles/04-which-way), and that's all it takes to let something look where it's going.

<<< @/code/projects/gfx/steps/21-a-road-through-points/src/road.zig#test

The last test measures the parts of the road with straight lines. My first version had only 100 parts, and they came out up to 10 % different, though the ruler was right: in a tight bend, a straight line cuts the corner. With 400 parts it's 1 %. When a test fails, the test can be wrong too.

`road.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/21-a-road-through-points`.

::: code-group
<<< @/code/projects/gfx/steps/21-a-road-through-points/src/road.zig [road.zig]
<<< @/code/projects/gfx/steps/21-a-road-through-points/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/motion/21-a-road-through-points) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
