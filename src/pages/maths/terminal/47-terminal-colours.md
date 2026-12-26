---
title: "Terminal colours"
description: "Sixteen colours, 256 or millions: how to find out what a terminal has, take the nearest, and stay readable with none."
group: "Terminal"
order: 3
step: 47-terminal-colours
---

# Terminal colours

Since [What a colour is](/maths/colour/23-what-a-colour-is), our programs have sent their colours as three numbers, and hoped for the best. On most terminals that works. But not on all, and there are places where colours do harm. Let's do it properly.

## Three generations

A terminal gets text, and between it **orders** that begin with the character `ESC`, written as `\x1b` in Zig. `\x1b[31m` means: from now on, red. Over the years, there have been three ways to say it:

| | the order | how many |
|---|---|---|
| around 1980 | `\x1b[31m` | 8, and later 16 with the bright ones |
| around 2000 | `\x1b[38;5;208m` | 256, by number |
| today | `\x1b[38;2;255;135;0m` | 16 million, as red, green and blue |

`38` is for the letters and `48` for what's behind them. `\x1b[0m` puts everything back.

**The sixteen** have names like red and bright blue, but no fixed look. Each terminal has its own, and many people have chosen theirs with care. If you say "red", then you get *their* red, one that's easy to read on their ground. For words like *error* and *ok*, that's exactly right.

**The 256** are the same everywhere, except for the first sixteen. Then comes a cube: six steps of red, times six of green, times six of blue, makes 216. Six steps aren't many, so there are 24 greys on top. 16 + 216 + 24 = 256.

<play-palette />

The six steps are 0, 95, 135, 175, 215 and 255. Between 0 and 95 there's a hole! Dark colours come out badly, but dark greys are fine, because they have a row of their own.

For the number of a colour in the cube, count as with digits, only in sixes:

$$
16 + 36 \cdot \text{red} + 6 \cdot \text{green} + \text{blue}
$$

with steps from 0 to 5. Orange, with red 5, green 2 and blue 0, is 16 + 180 + 12 = 208.

## The nearest one

If a terminal can't do 16 million, we take the nearest colour it has. You've written that function already: it's `nearest` from [Few colours](/maths/image-processing/43-few-colours). The palette is just another one.

<play-rainbow />

With 256 you see some steps, but it's still a rainbow. With sixteen, only a few stripes are left. Set the lightness to 95, and some places even turn white or grey. For a rainbow, sixteen aren't enough. For a red cross and a green tick, they are.

## What can this terminal do?

There's no way to simply ask that works everywhere. But terminals leave notes in the **environment**, a list of names and values that every program gets when it starts:

1. Is `NO_COLOR` set to something? Then someone doesn't want any colours. [Many programs](https://no-color.org) respect that, and so should yours.
2. Does the output go to a terminal at all? In a file, the orders would be nothing but junk between the words.
3. `COLORTERM` is `truecolor` or `24bit`: 16 million.
4. `TERM` has `256color` in it: 256.
5. Otherwise: sixteen.

## Never colour alone

About one man in twelve, and one woman in two hundred, sees red and green less differently than others. Someone reads your output in a file, someone else has it read aloud. So the colour must never be the only thing that tells you something. Write `✓ passed` in green and `✗ failed` in red, and not just two dots.

You can test that easily: switch the colours off, and see if you still understand everything.

::: tip Try it
Which number has the colour with full red, no green and full blue in the 256? And which steps of red, green and blue does number 46 have? Work it out, then check it with `zig build run -- table`.
:::

## In the project

How many colours there are:

<<< @/code/projects/gfx/steps/47-terminal-colours/src/palette.zig#depth

The table. Zig works it out while building, so the program only has to look it up:

<<< @/code/projects/gfx/steps/47-terminal-colours/src/palette.zig#table

And changing the colour, in whatever way the terminal understands:

<<< @/code/projects/gfx/steps/47-terminal-colours/src/palette.zig#change

```sh
zig build run              # the rainbow, with what your terminal can do and with less
NO_COLOR=1 zig build run   # the same without colours
zig build run -- table     # all 256, with their numbers
zig build run -- move      # the rainbow runs, and Ctrl+C stops it
```

Send it to a file, and there's no order in it, only words:

```text
$ zig build run | tail -n 2
✓ passed  217
✗ failed  1
```

<<< @/code/projects/gfx/steps/47-terminal-colours/src/main.zig#report

<<< @/code/projects/gfx/steps/47-terminal-colours/src/palette.zig#test

`palette.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/47-terminal-colours`.

::: code-group
<<< @/code/projects/gfx/steps/47-terminal-colours/src/palette.zig [palette.zig]
<<< @/code/projects/gfx/steps/47-terminal-colours/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/terminal/47-terminal-colours) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
