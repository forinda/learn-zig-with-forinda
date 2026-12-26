---
title: "ASCII art"
description: "Draw a photo with nothing but letters, by how much ink they have. And a ring that turns in the light."
group: "Terminal"
order: 1
step: 45-ascii-art
---

# ASCII art

The terminal has been our screen since the first step. This last stage is about the terminal itself: letters, dots, colours, bars, charts, and at the end a real app that you use with the keyboard.

We begin with the oldest trick. Before there were screens for pictures, people printed photos with letters. The set of letters that every computer knew was called ASCII, so this is ASCII art.

## Letters are greys

Look at a page of text from far away. It's grey. Look at a line of full stops, and it's nearly empty, while a line of `@` is quite dark. So each letter is a grey: it depends on how much **ink** it has.

You've used that before, for the ball in [The dot product](/maths/vectors/09-dot-product). There we took the usual row of letters, ` .:-=+*#%@`, and trusted it. Is it right? We can measure it. Draw each letter large, and count which part of its cell is filled. In two fonts for terminals, on average:

| letter | ` ` | `.` | `-` | `:` | `*` | `+` | `=` | `%` | `#` | `@` |
|---|---|---|---|---|---|---|---|---|---|---|
| ink in hundredths | 0 | 2 | 3 | 4 | 9 | 9 | 10 | **19** | **22** | 26 |

Not bad, but `%` and `#` are the wrong way round, `*`, `+` and `=` are nearly the same grey, and between `=` and `%` there's a large gap. Here's a better row:

| letter | ` ` | `.` | `:` | `!` | `c` | `o` | `O` | `@` |
|---|---|---|---|---|---|---|---|---|
| ink in hundredths | 0 | 2 | 4 | 8 | 12 | 16 | 21 | 26 |

Now for each piece of the photo: how much light does it have? Which letter comes closest?

One thing is unfair. Even `@` only fills a quarter of its cell, so nothing would ever get really bright. So we compare: the brightest place in the photo gets `@`, and all others are measured by that.

<play-letters />

## Two traps

**Letters are tall.** A cell is about twice as tall as it's wide. If you take a letter for each square of the photo, the coins turn into eggs. So take half as many lines as you'd think. Press *Square cells* to see it without that.

**Is the ground dark or bright?** In a dark terminal, the ink is the light. On white paper, it's the shade. So for paper, turn it around: the darkest place gets `@`.

::: tip Try it
A photo has 1200 × 800 pixels, and you want it 90 letters wide. How many lines will it have?
:::

## A ring in the light

In 2006 Andy Sloane wrote a C program in the shape of a ring, and it drew a ring that turned in the terminal. It became famous. You can now write it yourself, because you've already met each part of it:

<play-donut />

1. **The shape.** Lead a small [circle](/maths/angles/03-sine-and-cosine) round a large one. Two angles are enough to name each place on the ring.
2. **Turning.** Tip it forward, and turn it like a wheel, with [sine and cosine](/maths/transforms/16-turning-in-3d).
3. **From space to the screen.** What's further away [gets smaller](/maths/drawing/29-perspective).
4. **What's in front?** For each letter, remember how near its point is. Only something [nearer](/maths/drawing/30-what-is-in-front) may cover it.
5. **Light.** The arrow straight out of the surface, and the arrow to the lamp: their [product](/maths/drawing/31-light-and-shade) is the brightness. And then the letter.

## In the project

The letters:

<<< @/code/projects/gfx/steps/45-ascii-art/src/ascii.zig#letters

And the picture. `resize.average` from [Resizing](/maths/image-processing/40-resizing) does most of the work, because it mixes the light of each piece:

<<< @/code/projects/gfx/steps/45-ascii-art/src/ascii.zig#draw

```text
$ zig build run
:::::::::::::::::::::::::::::::::::::...................................
::::::::::::::::::::::::::::::::::::....................................
::::::::::!!!!!:::::::::::::::::!!!!::..............::!:::..............
:::::::!oOOOOOOoc!::::::::::::!!!!!!!!::.........:coooooooc!:...........
::::::cOOOOOOOOOOoc::::::::::!cc!!!!!!!:.......:coooooooooooc!..........
:::::cOOOOOOOOOOOOo!:::::::::!!c!!!!!!!:.......coooooooooooooc!.........
:::::cOOOOOOOOOOoooc::::::::::!!!!!!!!:.......:oOooooooooooocc!.........
:::::!OOOOOOOOOoooc!::::::::::::::::::........:ooOoooooooooccc!.........
::::::!oOOOOOooooc!::::::::::::::::::..........!ooooooooooccc!:.........
::::::::!ccoocc!!::::::::::::::::::::...........:coooooooccc!:..........
:::::::::::::::::::::ccoocc!:::::::::.............:!!!c!!!:.............
:::::::::::::::::::o@@@@@@@Oo!:::::::.....::::::........................
::::::::::::::::::o@@@@@@@@@Oo!::::::..:!cooooccc!:.....................
::::::::::::::::::O@@@@@@@OOOo!::::::.!coooooooooc!:....................
::::::::::::::::::o@@@@@OOOOOo::::::::ooooooooooccc!....................
:::::::::::::::::::cOO@OOOOoc!::::::::ooooooooccccc!:........:::::......
:::::::::::::::::::::!cccc!::::::::::.coooooocccccc!.......:!!!!!!::....
::::::!cooOooc!::::::::::::::::::::::.:!coooccccc!:.......:!!!!!!!:::...
::::cOOOOOOOOOOoc::::::::::::::::::::...:!!!!!!!::........:!!!!!!::::...
:::cOOOOOOOOOOOOOo:::::::::::!!!:::::......................::!!:::::....
::!OOOOOOOOOOOOOooc:::::::!!cccc!!!::.:!!::..................::::.......
::!OOOOOOOOOOOOoooc::::::!cccccc!!!:!oOOOOo!:...........................
:::oOOOOOOOOOOoooc!::::::!!ccc!!!!!!OOOOOOOo!............:!cccc!:.......
::::cOOOOOOOooooc!::::::::!!!!!!!!:!OOOOOOoc!...........:cooooooc:......
:::::!coooooocc!:::::::::::::!!:::::!cooooc!............:oooooocc!......
::::::::::::::::::::::::::::::::::::::::::...............!cooccc!.......
::::::::::::::::::::::::::::::::::::......................::!!::........
```

It's only text, so you can also send it to a file, paste it into a mail, or put it into a comment:

```sh
zig build run -- dark photo.ppm 100               # white letters on black, 100 in a line
zig build run -- paper photo.ppm 100 > photo.txt  # black letters on white, in a file
zig build run -- move                             # the ring turns, and Ctrl+C stops it
```

The ring:

<<< @/code/projects/gfx/steps/45-ascii-art/src/donut.zig#donut

<<< @/code/projects/gfx/steps/45-ascii-art/src/main.zig#move

<<< @/code/projects/gfx/steps/45-ascii-art/src/ascii.zig#test

`ascii.zig` and `donut.zig` are new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/45-ascii-art`.

::: code-group
<<< @/code/projects/gfx/steps/45-ascii-art/src/ascii.zig [ascii.zig]
<<< @/code/projects/gfx/steps/45-ascii-art/src/donut.zig [donut.zig]
<<< @/code/projects/gfx/steps/45-ascii-art/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/terminal/45-ascii-art) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
