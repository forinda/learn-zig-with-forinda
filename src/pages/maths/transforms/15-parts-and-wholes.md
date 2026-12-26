---
title: "Parts and wholes"
description: "Drawings made of parts that hang on other parts: a hand on an arm, a wheel on a bicycle. Each part knows only its place on its parent, and matrices do the rest, down the tree."
group: "Transforms"
order: 4
step: 15-parts-and-wholes
---

# Parts and wholes

A bicycle rides past. The valve on its front wheel goes round, but it also goes forward. So in the world it draws a strange, hopping curve. Do you want to find a formula for that?

You don't have to. The valve goes round **on the wheel**, the wheel sits **on the bicycle**, and the bicycle rides **on the road**. Each of those is easy.

## Each part knows its parent

Look at your own arm. Your hand hangs on the lower arm, the lower arm on the upper arm, and that on your shoulder:

<play-parts />

If you bend your elbow, you don't think about your fingers. They come along.

So every part gets two things: **which part it hangs on**, its **parent**, and its place **on that parent**. It knows nothing about the rest of the world.

A drawing made like that is a **tree**, and in games it's called a **scene graph**. Everything that hangs on a part goes along with it: the rider with the bicycle, the
helmet with the rider, the lamp with the helmet.

## Down the tree

Where's the valve in the world? Go from the top of the tree to the bottom and multiply:

$$
\text{wheel in the world} = \text{bicycle in the world} \cdot \text{wheel on the bicycle}
$$

A point on the wheel meets the right matrix first, which puts it on the bicycle. Then the left one puts that on the road. It's the same rule as in
[One matrix for all](/maths/transforms/14-one-matrix-for-all): from right to left.

Each part needs **one** multiplication, however deep in the tree it is, because its parent's matrix is finished already. You only have to do the parents first.

::: warning Parents first
If you do a wheel before its bicycle, it gets the bicycle's place from the **last** frame. In a game you see that as a hat that always comes a little too late. It's
a famous bug, and now you know where it comes from.
:::

## A wheel that rolls

One thing is missing: how far does the wheel turn? If it doesn't slip, the road it covers is as long as the piece of tyre that touched it. You know that from
[Radians](/maths/angles/02-radians): the length along a circle is the angle times the radius. So

$$
\text{angle} = -\frac{\text{ridden}}{\text{radius}}
$$

There's a minus because a wheel that rolls to the right turns clockwise, and our angles count the other way.

Look at the valve when it's at the bottom. For a moment it stands **still** on the road: the wheel carries it back exactly as fast as the bicycle carries it forward. That's what "doesn't slip" means.

::: tip Try it
A wheel has a radius of 0.35 metres. How often does it turn on a ride of 10 kilometres? And where in the tree would you put the pedals, so that they stay level while the cranks go round?
:::

## In the project

A part is its parent and its place on it. The parts are in one list, with parents before their children, so one loop is enough:

<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/part.zig#part

There are no pointers and there's no recursion. The parent is only a number, its place in the list. Many game engines do it like this because a list is quick to go through.

The bicycle has three parts, and the wheels say nothing about the road:

<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/main.zig#bicycle

To draw it, the camera comes in front of everything. It's one more matrix on the left:

<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/main.zig#draw

```text
$ zig build run
ridden 0.0: front hub at 2.40, 1.70 and its valve at 2.40, 3.40

              #
         #######
    ..o.##    .#o..
   .. o# .   . ## ..
   .  #  .. ..  #  .
   .......   .......
      .         .



ridden 1.5: front hub at 3.90, 1.70 and its valve at 5.21, 2.78

                 #
            #######
       ....##    .#...
      ..  #oo  .. ##oo.
      .  #o .. ..  #  .
      .......   .......
```

Each wheel has one spoke, drawn with `o`, and the valve is at its end. In the second picture the bicycle has ridden 1.5 to the right, and the spokes have turned with the road.

With `move` you ride past posts, and the camera rides along:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/main.zig#move

The bicycle stays in the middle of the picture, and the posts come towards you. Nobody told the posts to move. The camera moved.

<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/part.zig#test

The project's files:

::: code-group
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/part.zig [part.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/main.zig [main.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/place.zig [place.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/table.zig [table.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/matrix.zig [matrix.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/vector.zig [vector.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/hit.zig [hit.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/triangle.zig [triangle.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/cube.zig [cube.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/ball.zig [ball.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/turn.zig [turn.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/wave.zig [wave.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/canvas.zig [canvas.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/direction.zig [direction.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/circle.zig [circle.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/angle.zig [angle.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/src/geometry.zig [geometry.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/build.zig [build.zig]
<<< @/code/projects/gfx/steps/15-parts-and-wholes/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/transforms/15-parts-and-wholes) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
