---
title: "Braille dots"
description: "Eight dots in every character: the finest pixels a terminal has, for thin lines and photos in plain text."
group: "Terminal"
order: 2
step: 46-braille-dots
---

# Braille dots

With `▀`, a character holds two pixels. That's fine for pictures in colour, but a thin line looks like a staircase of bricks. For charts you want something finer.

There is something, and it comes from an unexpected place. In 1824, Louis Braille was 15 years old, and blind himself, when he worked out a script to read with your fingertips. Each letter is a small pattern of raised dots. Because every script belongs into a computer, all its patterns are in **Unicode**, the big list of all characters. Each one has two columns of four dots. So with these we get **eight** pixels in every character.

## Eight dots are eight bits

<play-cell />

Each dot is on or off, so a pattern is a number of eight bits, from 0 to 255. And the characters stand in exactly this order: the empty one is number `0x2800`, and then come all the others. So the character for a pattern is

$$
\text{0x2800} + \text{pattern}
$$

No table of 256 characters, just an addition.

Only the order of the bits is odd: down the left with 1, 2, 4, down the right with 8, 16, 32, and then the bottom row with 64 and 128. That has a reason. Braille has six dots, three on each side, and the fourth row was added much later. So it came last.

There's another advantage. A character is about twice as tall as it's wide, and it's 2 dots wide and 4 dots high. So the dots are as far apart across as down, and a circle stays a circle.

There's a price, too. A character has one colour for all its eight dots.

## A knot of two waves

To see how fine they are, we need something with thin lines. Take a wave from [Waves](/maths/angles/05-waves), and let it move a point left and right. Take a second one, and let it move the same point up and down. If both are equally fast, you get a circle, or an ellipse. If one goes back and forth three times while the other does it twice, you get a knot:

<play-knot />

Press *Small pixels* and compare. It's the same knot, in the same number of characters.

These curves are named after Jules Lissajous, who made them in 1857 with light and two tuning forks. From the knot, he could see whether the two were in tune: only then does it stand still.

::: tip Try it
Which pattern draws a straight line down the left side of a character? Add up the numbers in the figure. And a line down the right side?
:::

## In the project

Which bit, and which character:

<<< @/code/projects/gfx/steps/46-braille-dots/src/dots.zig#bit

The sheet. `set` finds the character, and turns on one bit in it with `|=`, so the other dots stay as they are:

<<< @/code/projects/gfx/steps/46-braille-dots/src/dots.zig#dots

[`Line`](/maths/drawing/27-lines-on-pixels) only gives out places and doesn't care what happens there. So it works for dots as well. And the knot joins its points with it:

<<< @/code/projects/gfx/steps/46-braille-dots/src/dots.zig#knot

A photo has to be black and white for this. That's what [passing on the rest](/maths/image-processing/43-few-colours) was good for:

<<< @/code/projects/gfx/steps/46-braille-dots/src/main.zig#photo

```text
$ zig build run
⠀⠀⢀⣠⠤⠒⣒⣒⠭⠭⠛⠛⠛⠉⠉⠉⠉⠛⠛⠛⠭⠭⣒⣒⠒⠤⣄⡀⠀⠀
⣠⠊⣁⠔⠊⠉⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠉⠑⠢⣈⠑⣄
⣧⠞⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠳⣼
⡟⡄⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢠⢻
⢣⠈⠣⢄⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡠⠜⠁⡜
⠀⠓⡄⠀⠑⠢⣀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣀⠔⠊⠀⢠⠚⠀
⠀⠀⠈⠑⠤⡀⠀⠑⠤⢄⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡠⠤⠊⠁⢀⠤⠊⠁⠀⠀
⠀⠀⠀⠀⠀⠈⠒⢄⣀⠀⠑⠒⢄⣀⠀⠀⣀⡠⠒⠊⠀⣀⡠⠒⠁⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠑⠤⢄⣀⠤⠕⠪⠤⣀⡠⠤⠊⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⡠⠤⠒⠉⠀⡱⠶⠶⢎⠀⠉⠒⠤⢄⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⣀⡠⠔⠊⣉⣀⠤⠒⠊⠉⠀⠀⠀⠀⠉⠑⠒⠤⣀⣉⠑⠢⢄⣀⠀⠀⠀
⣤⣖⠭⠤⠒⠊⠉⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠉⠑⠒⠤⠭⣲⣤

⠀⢀⠀⢀⠀⠀⡀⠀⠀⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠁⠀⠈⠀⠀⠈⠀⠀⠀⠂⠀⠀⠄⠀⠀⡀⢀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠁⠀⠀⠂⠀⠐⡠⣥⣲⣲⡲⡤⣀⠀⠀⡀⠀⠀⢀⠀⠀⠀⠀⠀⡀⡂⡂⠂⠌⡀⠂⠈⠀⠀⠀⠀⡀⠀⠀⠀⢀⢠⢰⢰⢢⡒⡄⡄⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠠⠐⠀⠀⣰⢽⢯⣗⣷⣳⢯⣻⡺⣜⢀⠀⠀⠀⠀⠀⠀⠀⠄⠨⢀⢂⠂⠅⡁⡂⠡⠀⠀⠀⠀⠀⠀⠀⠀⢤⣣⡳⡝⣜⢎⢎⡎⡎⣆⠢⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⢰⣝⣯⢿⣺⣞⡾⡽⡮⣫⢞⢆⠂⠀⠀⢀⠀⠄⠀⠀⠨⢐⠐⡨⠐⡀⢂⠈⡀⠀⠀⠀⠀⠀⠀⡸⡜⣖⢵⡹⡜⡎⡇⡇⡇⡇⡣⡡⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠁⠀⠀⢸⣺⡽⡯⣷⣳⢯⢯⡫⡮⡳⡑⡁⠀⠀⠀⠀⠀⠀⠀⠈⠀⠂⠂⠂⠂⠐⠀⠀⠀⠀⠀⠀⠀⠀⡇⡯⡺⡜⣎⢮⢺⢸⢸⢸⠨⡒⠔⡀⠀⠀⠀⠀⠀⠀⠀
⠀⠠⠀⠁⠀⢣⢟⣯⣗⡯⣳⢳⡹⡜⡎⡊⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠀⠁⠈⠀⠀⠀⠀⠀⠀⠀⠄⠀⠪⡝⡮⡳⡱⣕⢕⢕⢕⢅⠣⡊⡂⠀⠀⠀⠀⠀⠀⠀⠀
⠀⢀⠀⠀⠀⠀⠑⠝⡚⡮⢳⠣⡓⡑⠐⠀⠀⠀⠀⠀⠀⠂⠀⠀⠂⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠱⢹⢪⡣⡣⡣⡣⢱⠨⡊⡐⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠈⠀⠀⠀⠀⠈⠀⠁⠀⠀⠀⠀⠀⢀⣀⣄⣢⣀⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⠀⠀⠀⠀⠀⠀⠡⠑⡑⡑⡘⠐⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠁⠀⠈⠀⠀⢀⠈⠀⠀⠀⡀⠀⠀⠀⢀⣴⣿⣿⣿⣷⣷⣿⡲⡀⠀⠀⠈⠀⠀⠀⠠⠀⠀⠂⠀⡀⡀⡀⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠠⠀⠂⠀⠀⠀⠀⠀⢀⠀⠀⠀⠀⠄⣺⣿⣿⣿⣿⣿⣟⣯⡿⣕⠄⠀⠀⠀⠀⠀⠀⠀⡄⡆⡇⡎⡪⡢⡢⡡⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠈⠀⠀⠄⠀⠀⠀⢀⠀⠀⢿⣿⣿⣿⣿⣯⢿⣳⣻⢕⠅⠀⠀⠀⠂⠀⠀⡎⡪⡪⡸⡨⡪⢢⢱⠨⡢⢁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠁⠀⠈⠀⠀⠠⠀⠀⠀⠀⡀⠀⠀⠀⠩⡻⣿⣿⣟⡾⡯⣗⠗⠅⠀⠀⠀⠀⠀⠀⠨⡪⡪⡪⡪⢪⢸⢨⠢⡃⡪⡀⠂⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠠⠐⠀⠀⠂⠀⠀⠀⠠⠀⠀⠀⠀⠀⠀⠈⠘⠕⠏⠏⠫⠂⠁⠀⠀⠀⠀⠀⠀⠀⠨⠸⡸⡸⡸⡘⡔⡑⢌⠢⡂⠂⠁⠀⠀⠀⠀⠀⠀⡀⠂⠁⡀⠁⡀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⣠⣰⢴⣲⣲⣔⡄⡄⠀⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠠⠀⠀⠀⠄⠀⠀⠁⠕⡱⡘⡌⠆⢕⠡⢊⠠⠁⠀⠀⠀⠀⠀⠀⠄⠀⠂⠁⠀⠄⠀⠄⠀⠀⠀
⠀⠁⠀⢄⣟⡾⣞⣯⢷⣳⣳⢽⣺⡢⠄⠀⠀⡀⠀⠀⠀⢀⠀⠄⠂⠀⠀⠀⠀⠀⠀⠀⠀⠀⠐⠈⠨⠈⠂⠈⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⠁⠄⠁⡀⠂⠀⡀⠀⠀⠀
⠀⠠⢐⣿⢽⣻⣽⣞⣯⢷⢯⡻⡮⣫⢎⠄⠀⠀⠀⠀⠁⠀⠀⡀⢄⢐⢀⠂⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠐⠀⠀⠠⠀⠀⠀⠀⠀
⠀⠀⣪⣟⣿⡽⣞⣷⣫⢿⢝⡽⣹⢪⡣⡡⠀⠀⠀⠀⠀⠠⡁⡂⡂⡂⡂⠢⠐⠀⢀⣔⡴⣲⡢⡄⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠁⠰⣻⣞⡿⣽⢾⢽⢝⣗⢝⡎⣇⢇⠂⠀⠀⠀⠁⠀⡁⡂⡂⡂⡂⢂⠡⢈⠀⣗⣗⡯⣗⡟⡮⣑⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⢄⢔⢠⠠⠀⠀⠀⠀⠀⠀⠀
⠀⢀⠀⠱⡹⡯⡯⣯⣫⡳⡕⣇⢏⢒⠄⠀⠀⠀⠀⠀⠀⠀⠂⡂⢂⠂⡂⠐⠀⠈⣞⣵⢯⡳⣝⢝⠔⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢠⢣⢣⠣⡣⢣⢑⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠉⠝⢜⠪⡚⠜⠌⠂⠁⠀⠀⠀⠀⠐⠀⠀⠀⠀⠀⠐⠀⠀⠈⠀⠀⠀⠣⠫⡓⠕⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢘⢜⢜⢜⠜⢌⠢⠁⠀⠀⠀⠀⠀
⠀⠁⠀⠠⠐⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡀⠀⠀⠀⠊⠜⡐⠅⢃⠐⠀⠀⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠀⠀⠀⠀⠀⠀⠀⠂⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
```

That's text, not a picture. You can select it and copy it.

```sh
zig build run -- photo photo.ppm 100   # a photo of yours, in dots, 100 characters wide
zig build run -- move                  # the knot turns, and Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/46-braille-dots/src/main.zig#move

<<< @/code/projects/gfx/steps/46-braille-dots/src/dots.zig#test

`dots.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/46-braille-dots`.

::: code-group
<<< @/code/projects/gfx/steps/46-braille-dots/src/dots.zig [dots.zig]
<<< @/code/projects/gfx/steps/46-braille-dots/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/terminal/46-braille-dots) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
