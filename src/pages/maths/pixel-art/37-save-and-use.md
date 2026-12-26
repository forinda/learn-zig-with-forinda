---
title: "Save and use"
description: "Keep a drawing in a file you can read, make it larger without spoiling it, and ride through a small game with it."
group: "Pixel art"
order: 6
step: 37-save-and-use
---

# Save and use

You can draw, go back, and make things move. But when you press `q`, it's all gone. So now drawings go into a file, and then out into the world: as a picture, and into a game.

<play-ride />

## A file you can read

How should a drawing look in a file? There are formats for pictures, but none of them knows our palette with its marks, or how long a frame stays. So we make one, and it's short:

```text
pixel art 1
size 18 16
each 150
loop round
color k #23262f
color o #f8682f
rows
........ooo.......
.......ooooo......
…
```

It's text. That costs a few bytes more than it has to, and it's worth a lot. You can open it, understand it, and change it by hand. If you keep your work in Git, you even see which pixel changed.

The first line says what it is, and which version. If the format changes one day, a program can tell an old file from a new one.

## Don't trust a file

You know what your program writes. But what does it **read**? Perhaps a letter to your aunt. Perhaps a drawing where somebody deleted a line by hand. Perhaps a size of 5,000,000 × 5,000,000.

So everything is checked while reading, and each mistake has a name of its own: `RowsNotEquallyLong`, `UnknownMark`, `NumberOutOfRange`. After that, the rest of the program can rely on a drawing being in order, and never has to ask again.

Saving can go wrong as well. Imagine the power fails when half of the file is written. The old drawing is gone, and the new one isn't there. So we write into a **second** file beside it first, and then give it the old one's name. That happens at once or not at all. You know the trick from [saving a season](/guide/file-io/44-saving-as-json).

## Larger, but in whole steps

A drawing of 18 × 16 pixels is as large as a grain of rice on most screens. To show it to anyone, you have to make it larger. For that, go through the pixels of the **large** picture, and ask for each: which pixel of the drawing is here? With three times the size, that's

$$
\lfloor x / 3 \rfloor
$$

The brackets mean "rounded down". So the columns 0, 1 and 2 all show column 0 of the drawing.

What about two and a half times?

<play-enlarge />

Then column 0 gets three columns, column 1 gets two, column 2 gets three again. All of them should be squares of the same size, and with pixel art you notice at once. **So only ever use whole numbers.** For photos it's different, and that comes in the next stage.

## Touching

In the game, when do you hit a stone? In [Did it hit?](/maths/vectors/11-did-it-hit) we used circles and boxes. But a box around the rider has a lot of air in it. You'd crash into a stone that you never touched, and be cross.

With sprites it can be exact. Lay both on the same pixels, and look: is there a pixel that's painted in **both**? Then they touch. It's a few hundred looks for each step, and that's nothing for a computer.

::: tip Try it
A drawing with 16 columns is enlarged to 40. How many times is that, and how many columns does each pixel get? Which size would you take instead?
:::

## In the project

Writing the file, and reading it:

<<< @/code/projects/gfx/steps/37-save-and-use/src/art.zig#write

<<< @/code/projects/gfx/steps/37-save-and-use/src/art.zig#parse

<<< @/code/projects/gfx/steps/37-save-and-use/src/art.zig#file

`s` in the editor doesn't write anything by itself. It only says that somebody should save, and `main.zig` does it. So the editor's tests still need no files. And `q` asks first, if there's something you haven't saved.

The file to look at, and the picture for showing it around:

```text
$ zig build run
pixel art 1
size 18 16
each 150
loop round
color k #23262f
color o #f8682f
color r #d23c32
color s #e8b48c
color b #2f6fe0
color w #f5f3ea
color g #8c93a3
rows
........ooo.......
.......ooooo......
.......osss.......
.....bbb.s........
...

the file: 769 bytes
```

<<< @/code/projects/gfx/steps/37-save-and-use/src/art.zig#picture

The game. The pedals turn with the way, and not with the clock. So the faster you ride, the faster they go:

<<< @/code/projects/gfx/steps/37-save-and-use/src/ride.zig#ride

<<< @/code/projects/gfx/steps/37-save-and-use/src/ride.zig#touch

Nobody wrote down where the stones are. Each has a number, and the number gives its place, so the road never ends:

<<< @/code/projects/gfx/steps/37-save-and-use/src/ride.zig#stones

And now **your** rider:

```sh
zig build run -- draw my.art     # draw, and save with s
zig build run -- play my.art     # ride with it. Space jumps, and q quits
zig build run -- export my.art   # my.ppm, eight times as large
```

If you'd rather change the rider that comes with it, open `draw src/rider.art`. It's built into the program, so after the next build it's in the game. And if you only want to watch:

```sh
zig build run -- move            # it jumps by itself, and Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/37-save-and-use/src/main.zig#play

<<< @/code/projects/gfx/steps/37-save-and-use/src/ride.zig#test

That was the stage. You've built a real tool, and used it to make something for a program of your own. From here on, no picture in your games has to be somebody else's.

`art.zig`, `ride.zig` and `rider.art` are new in this step, and `editor.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/37-save-and-use`.

::: code-group
<<< @/code/projects/gfx/steps/37-save-and-use/src/art.zig [art.zig]
<<< @/code/projects/gfx/steps/37-save-and-use/src/ride.zig [ride.zig]
<<< @/code/projects/gfx/steps/37-save-and-use/src/rider.art{text} [rider.art]
<<< @/code/projects/gfx/steps/37-save-and-use/src/editor.zig [editor.zig]
<<< @/code/projects/gfx/steps/37-save-and-use/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/pixel-art/37-save-and-use) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
