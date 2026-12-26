---
title: "Perspective"
description: "Why far things look small, and the one division that turns a place in space into a pixel: with it, a road runs to the horizon."
group: "Drawing"
order: 3
step: 29-perspective
---

# Perspective

Stand on a long, straight road. Its two edges are the same distance apart everywhere, and still they meet in one point far away. The poles beside it get smaller and smaller. You know that they're all equally high. But your eye doesn't see it like that, and neither does a camera.

The [cube](/maths/vectors/10-cross-product) from earlier simply left out how far away its corners were. That was good enough for a cube. For a road you need the real thing, and it's one single division.

## A pane of glass

Hold a pane of glass in front of you and close one eye. Now paint on the glass exactly what you see behind it. That painting is the picture we want.

From the side it looks like this. From the top of the tree, a ray of light goes straight to your eye, and it goes through the glass on the way:

<play-eye />

There are two triangles, a small one from the eye to the glass, and a large one from the eye to the tree. They have the same shape, only not the same size. So the small one is as much smaller as the glass is nearer:

$$
\text{on the glass} = \text{height} \times \frac{\text{distance of the glass}}{\text{distance of the tree}}
$$

A tree of 4 metres that's 8 metres away, with the glass at 2 metres: 4 × 2 / 8 = 1 metre. Twice as far away, it's half as tall. That's all of perspective: **divide by the distance**.

## To a pixel

Give every place three numbers, all measured from your eye: how far to the **right**, how far **up**, and how far **ahead**. The first two are divided by the third. Then two small things are left:

- The glass has a size in pixels. The **zoom** says how many pixels a metre gets if it's one metre away.
- What's straight ahead belongs in the middle of the picture, and rows count down.

$$
\begin{aligned}
\text{column} &= \text{middle} + \text{right} \times \frac{\text{zoom}}{\text{ahead}} \\[4pt]
\text{row} &= \text{middle} - \text{up} \times \frac{\text{zoom}}{\text{ahead}}
\end{aligned}
$$

With a zoom of 50 and the middle at (100, 50), something 3 metres to the right, 2 metres down and 10 metres ahead is at column 100 + 3 × 5 = 115, and row 50 + 2 × 5 = 60.

<play-drive />

## The horizon

Take something that's exactly as high as your eye. Then "up" is 0, and 0 divided by anything is 0. So it's always on the middle row, near or far. That's the **horizon**.

It's useful to know when you look at a photo. Everything that crosses the horizon is as high as the camera was. If it goes through the people's eyes, the photographer was standing. If it goes through their knees, they were lying in the grass.

And the road? It lies *below* your eye by the same amount everywhere. The further away, the less of that is left, so it climbs up towards the horizon and never quite gets there.

## Wide and narrow

How much do you see from top to bottom? A narrow view of 20 degrees is like binoculars. Everything is large, and far and near things look nearly equally large. A wide view of 90 degrees makes near things huge and far things tiny, and that feels fast. Many games make the view a little wider when you speed up.

The zoom follows from the angle. Half of the picture's height lies across from half of the angle, and that's what a [tangent](/maths/angles/03-sine-and-cosine) is, the sine divided by the cosine:

$$
\text{zoom} = \frac{\text{height of the picture} / 2}{\tan(\text{angle} / 2)}
$$

::: warning Never behind you
What about something 5 metres *behind* you? The formula divides by -5 and happily gives you a pixel, upside down and on the wrong side. And at 0 it can't divide at all. So leave out everything that's nearer than, say, a metre. This limit is called the **near plane**.
:::

::: tip Try it
A house is 6 metres high, and with a zoom of 500 you see it 30 pixels tall. How far away is it?
:::

## In the project

The camera is the formula from above:

<<< @/code/projects/gfx/steps/29-perspective/src/camera.zig#camera

A place is an `Arrow3`, as for the ball and the cube. Only be careful with the third number: there it grew **towards** you, and here it grows **away** from you.

```text
$ zig build run
a pole of 5 m
away  foot in row  tall
 5 m          436   519
10 m          353   259
20 m          311   129
40 m          291    65
80 m          280    32
```

Each time the distance doubles, the pole is half as tall. The foot moves up towards row 270, the middle of a picture with 540 rows.

Below the table, there's a road in your terminal. It looks far better as a picture:

```sh
zig build run -- save road.ppm
```

The road is made of strips, 4 metres long. Each is a flat shape with four corners, and each corner goes through the camera. Then it's two [filled triangles](/maths/drawing/28-filled-triangles):

<<< @/code/projects/gfx/steps/29-perspective/src/road3d.zig#draw

You know the rest too. The strips are drawn from far to near, so that near things cover far ones. The [fog](/maths/colour/26-see-through-colours) hides what's far away, and it also hides that the road ends after 200 metres. And the bends? The road doesn't bend at all. Each strip is moved a bit to the side, more the further away it is. Racing games did it like
that for years.

With `move`, you drive:

```sh
zig build run -- move   # Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/29-perspective/src/main.zig#move

<<< @/code/projects/gfx/steps/29-perspective/src/camera.zig#test

`camera.zig` and `road3d.zig` are new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/29-perspective`.

::: code-group
<<< @/code/projects/gfx/steps/29-perspective/src/camera.zig [camera.zig]
<<< @/code/projects/gfx/steps/29-perspective/src/road3d.zig [road3d.zig]
<<< @/code/projects/gfx/steps/29-perspective/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/drawing/29-perspective) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
