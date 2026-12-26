---
title: "Light and shade"
description: "How bright a surface is, why a few flat triangles can look round, and a road over hills in the light of the setting sun."
group: "Drawing"
order: 5
step: 31-light-and-shade
---

# Light and shade

Draw a ball in one colour, and it's a circle. Make one side bright and the other dark, and suddenly it's a ball. Your eye reads shapes from light. So this last step makes the biggest difference of all, and you already know nearly everything in it.

## Which way it faces

At noon the sun burns, and in the evening it only warms you. It's the same sun. But in the evening its rays come in flat, and the same light is spread over much more ground:

<play-lamp />

If the rays fall straight onto the ground, it gets all of the light. If they come in at 60 degrees from that, they're spread over twice the ground, and it gets half. That number is the cosine of the angle, and for two arrows that are 1 long it's the [dot product](/maths/vectors/09-dot-product):

$$
\text{light} = \max(0,\; n \cdot l)
$$

Here $n$ is the arrow that points straight out of the surface, called the **normal**, and $l$ points **to** the sun. If the dot product is below 0, the surface faces away. It can't get less than no light, so `max` stops at 0.

You had this formula for the ball made of characters. Now it gets colours, and a whole landscape.

## The shade isn't black

In the shade of a tree you can still read a book. Light comes from the sky, and from everything around that's lit. To follow all of that is hard, and films do it for hours for each picture. Games often use a simple trick: they add a little light **from everywhere**.

$$
\text{seen} = \text{colour} \times (\text{around} + \text{sun} \times \max(0,\; n \cdot l))
$$

For each of red, green and blue on its own, and with [light](/maths/colour/24-half-the-light) and not with numbers. The light from around is a little blue, because it comes from the sky. That's why shadows on snow are blue. In the evening the sun is orange and everything else stays blue, and that's all there is to a sunset.

## Where the arrow comes from

For a **flat triangle**, take two of its edges. Their [cross product](/maths/vectors/10-cross-product#in-3d) is square to both, so it points straight out.

For **hills**, you have a function that tells you how high the ground is. See how much it rises half a metre to the left and right, and half a metre ahead and behind. If it rises by $a$ for each metre to the right, and by $b$ for each metre ahead, the arrow is

$$
n = (-a,\; 1,\; -b)
$$

and then made 1 long. On flat ground both are 0, and it points straight up. If the ground rises to the right, it leans to the left. That's what you'd do too, if you stood there.

## Round, with flat sides

A column with eight flat sides looks like one with eight flat sides. You could give it a hundred. But there's a much cheaper way:

<play-column />

With **Smooth**, there's one arrow for each corner instead of one for each side, and it points where it would on a *round* column. Work out the light at the corners, and let it run from one to the next. The column still has eight sides, and only its outline gives it away.

The figure mixes the arrows, and then works out the light for each stripe. The program below works out the light at the corners, and mixes the colours, as in [Filled triangles](/maths/drawing/28-filled-triangles). That's less work and looks nearly the same, unless the triangles are large.

::: info Mixing on something that leans away
On the screen, [halfway isn't halfway](/maths/drawing/30-what-is-in-front#halfway-isnt-halfway). That's true for colours too. So each corner's share is multiplied by its nearness, and then all three are divided by their sum, so that they're 1 together again.
:::

::: tip Try it
The sun stands 30 degrees above the horizon. How much of its light does flat ground get? And a wall that faces the sun?
:::

## What's missing

Real **shadows**. A pine is dark on the side away from the sun, but it doesn't throw a shadow on the grass. For that, each spot would have to ask: "is there anything between me and the sun?" Games answer it with a trick you'd come up with yourself by now. They first draw a [depth picture](/maths/drawing/30-what-is-in-front) from where the sun is. What the sun can't see is in the shadow.

## In the project

The lamp is the formula from above:

<<< @/code/projects/gfx/steps/31-light-and-shade/src/lamp.zig#lamp

```text
$ zig build run
lamp above, white wall
leans  light  colour
   0°   1.00  #ffffff
  30°   0.86  #efefef
  60°   0.50  #bcbcbc
  80°   0.17  #747474
  90°   0.00  #000000
 120°   0.00  #000000
```

`DepthPicture` gets a second way to draw a triangle, with a colour for each corner:

<<< @/code/projects/gfx/steps/31-light-and-shade/src/depth.zig#triangle

Then the land. The road goes up and down and bends, and away from it there are hills:

<<< @/code/projects/gfx/steps/31-light-and-shade/src/hills.zig#land

The day is a table of three moments: night, the moment when the sun touches the horizon, and day. Everything in between is a mix:

<<< @/code/projects/gfx/steps/31-light-and-shade/src/hills.zig#day

Drawing it brings the whole stage together, triangles, camera, depth and light, with the fog from [See-through colours](/maths/colour/26-see-through-colours) on top:

<<< @/code/projects/gfx/steps/31-light-and-shade/src/hills.zig#draw

Save it, and look at it large:

```sh
zig build run -- save hills.ppm   # just before sunset
zig build run -- move             # drive, and Ctrl+C stops it
zig build run -- day              # let the sun go round
```

<<< @/code/projects/gfx/steps/31-light-and-shade/src/main.zig#move

That's a 3D picture with hills, trees, fog and a sunset, and there's no library in it. **Every single pixel comes from code you've read.**

<<< @/code/projects/gfx/steps/31-light-and-shade/src/hills.zig#test

`lamp.zig` and `hills.zig` are new in this step. `depth.zig` has the new triangle, in `fill.zig` there's only a `pub` more, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/31-light-and-shade`.

::: code-group
<<< @/code/projects/gfx/steps/31-light-and-shade/src/lamp.zig [lamp.zig]
<<< @/code/projects/gfx/steps/31-light-and-shade/src/hills.zig [hills.zig]
<<< @/code/projects/gfx/steps/31-light-and-shade/src/depth.zig [depth.zig]
<<< @/code/projects/gfx/steps/31-light-and-shade/src/fill.zig [fill.zig]
<<< @/code/projects/gfx/steps/31-light-and-shade/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/drawing/31-light-and-shade) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
