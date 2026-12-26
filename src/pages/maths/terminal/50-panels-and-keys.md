---
title: "Panels and keys"
description: "Split the window without gaps, move the focus with the keys, and follow when the window changes its size."
group: "Terminal"
order: 6
step: 50-panels-and-keys
---

# Panels and keys

You now have letters, dots, colours, bars and charts. What's missing for an app is a **place** for each of them, and a way to **talk** to it. So this step is about the window: how to split it up, which part gets the keys, and what to do when someone drags its corner.

## Splitting without gaps

A window is 24 characters wide. A list shall get one fifth of it, and two charts two fifths each. But a fifth of 24 is 4.8, and there's no such thing as 0.8 characters.

If you round each size down, you get 4 + 9 + 9 = 22. Two characters belong to nobody, and there's a gap at the right edge. If you round to the nearest, it's sometimes one too many.

Don't round the sizes, round the **borders** between them:

$$
\text{border} = \left\lfloor \text{width} \cdot \frac{\text{all shares before it}}{\text{all shares}} \right\rfloor
$$

For 24 that's 0, 4, 14 and 24. Each part goes from its border to the next, so there can't be a gap, and none overlaps another. The last border is always the whole width. The parts are 4, 10 and 10.

<play-shares />

The same trick helps with pixels, with time, and when you share out a bill.

## Who gets the keys?

With three panels, what does "arrow down" mean? In the list, the next line. In a chart, something else. So exactly one panel has the **focus**, and it gets the keys. `Tab` moves the focus on, and after the last panel comes the first.

You must be able to **see** which one has it. We draw its border in a bright colour, and also with thick lines, for terminals without colours.

<play-panels />

## When the window changes

People make windows larger, smaller, or half as wide as the screen. The program has to notice, and there's a simple way: ask for the size before each frame. If it's another one, start with a new, empty table of cells, and send everything once.

A layout for a large window doesn't work in a tiny one. So decide **what's most important**. In ours, the list and the chart always stay. If there are fewer than 16 lines, the numbers go. If a chart is narrower than 30 characters, its axis goes. And if the panel with the focus vanishes, the focus has to move, or else the keys would do something that nobody sees.

::: tip Try it
A window is 31 characters wide, and three panels share it, 1 to 1 to 1. Where are the borders, and how wide is each panel? How wide would they be if you rounded each size down?
:::

## In the project

An area, and how it's split:

<<< @/code/projects/gfx/steps/50-panels-and-keys/src/panel.zig#area

The border, and text that never leaves its area:

<<< @/code/projects/gfx/steps/50-panels-and-keys/src/panel.zig#look

The size of the window. Linux and macOS answer one question, and Windows another:

<<< @/code/projects/gfx/steps/50-panels-and-keys/src/window.zig#size

`Screen` from [A cursor and a pen](/maths/pixel-art/33-a-cursor-and-a-pen) could only do simple letters. Now a cell can hold any character, and it knows how many colours there are. And there's something new that has nothing to do with looks: **safety**. A text from a file could have orders for your terminal in it. So everything that can't be seen becomes a `?`:

<<< @/code/projects/gfx/steps/50-panels-and-keys/src/screen.zig#screen

The app itself. The layout is a function of the size and nothing else, so we can test it without a window:

<<< @/code/projects/gfx/steps/50-panels-and-keys/src/waves.zig#layout

<<< @/code/projects/gfx/steps/50-panels-and-keys/src/waves.zig#app

`zig build run` prints it for a large and for a small window:

```text
$ zig build run
┏━ wave ━━━━━━━━━┓┌─ chart ────────────────────────────────────────────┐
┃> sine          ┃│      5 ┤⠀⠀⠀⡠⠚⠉⠑⢄⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢠⠒⠉⠑⢢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀│
┃  square        ┃│        │⠀⠀⡔⠁⠀⠀⠀⠈⢆⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢰⠁⠀⠀⠀⠀⢱⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀│
┃  saw           ┃│        │⠀⡔⠁⠀⠀⠀⠀⠀⠈⢢⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡰⠁⠀⠀⠀⠀⠀⠀⠱⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀│
┃  triangle      ┃│        │⡸⠀⠀⠀⠀⠀⠀⠀⠀⠘⢄⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢠⠃⠀⠀⠀⠀⠀⠀⠀⠀⢣⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀│
┃                ┃│      0 ┤⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠸⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢀⠇⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡇⠀⠀⠀⠀⠀⠀⠀⠀⠀│
┃                ┃│        │⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠑⡄⠀⠀⠀⠀⠀⠀⠀⢀⠎⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⢆⠀⠀⠀⠀⠀⠀⠀⠀│
┃                ┃│        │⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠣⡀⠀⠀⠀⠀⠀⠀⡜⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠘⡄⠀⠀⠀⠀⠀⠀⡠│
┃                ┃│        │⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠣⡀⠀⠀⠀⠀⡜⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠘⡄⠀⠀⠀⠀⡠⠃│
┃                ┃│     -5 ┤⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠘⢤⣀⡠⠎⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠢⣀⣠⠜⠀⠀│
┃                ┃└────────────────────────────────────────────────────┘
┃                ┃┌─ numbers ──────────────────────────────────────────┐
┃                ┃│now      -2.41                                      │
┃                ┃│high      5.00                                      │
┃                ┃│speed     4.00                                      │
┃                ┃│                                                    │
┗━━━━━━━━━━━━━━━━┛└────────────────────────────────────────────────────┘
tab next panel  up/down another wave  q quits
┏━ wave ━━━━┓┌─ chart ─────────────────┐
┃> sine     ┃│⠀⢀⠞⠙⢆⠀⠀⠀⠀⠀⠀⠀⠀⠀⢠⠎⠙⢄⠀⠀⠀⠀⠀⠀⠀│
┃  square   ┃│⠀⡎⠀⠀⠘⡄⠀⠀⠀⠀⠀⠀⠀⢀⠇⠀⠀⠘⡄⠀⠀⠀⠀⠀⠀│
┃  saw      ┃│⡜⠀⠀⠀⠀⠘⡄⠀⠀⠀⠀⠀⠀⡜⠀⠀⠀⠀⢱⠀⠀⠀⠀⠀⠀│
┃  triangle ┃│⠁⠀⠀⠀⠀⠀⢇⠀⠀⠀⠀⠀⢠⠃⠀⠀⠀⠀⠀⢇⠀⠀⠀⠀⠀│
┃           ┃│⠀⠀⠀⠀⠀⠀⠈⡆⠀⠀⠀⢀⠎⠀⠀⠀⠀⠀⠀⠘⡄⠀⠀⠀⠀│
┃           ┃│⠀⠀⠀⠀⠀⠀⠀⠱⡀⠀⠀⡸⠀⠀⠀⠀⠀⠀⠀⠀⠱⡀⠀⠀⡜│
┃           ┃│⠀⠀⠀⠀⠀⠀⠀⠀⠳⣄⡴⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠣⣀⡼⠀│
┗━━━━━━━━━━━┛└─────────────────────────┘
tab next panel  up/down another wave  q
```

And here it runs. In every frame the same: is the window another one? Which keys were pressed? What's new?

<<< @/code/projects/gfx/steps/50-panels-and-keys/src/main.zig#app

```sh
zig build run -- app    # tab, arrows, and q quits. Drag the window's corner!
zig build run -- move   # the window grows and shrinks by itself, and Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/50-panels-and-keys/src/main.zig#move

<<< @/code/projects/gfx/steps/50-panels-and-keys/src/waves.zig#test

`panel.zig`, `waves.zig` and `window.zig` are new in this step, and `chart.zig`, `screen.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/50-panels-and-keys`.

::: code-group
<<< @/code/projects/gfx/steps/50-panels-and-keys/src/panel.zig [panel.zig]
<<< @/code/projects/gfx/steps/50-panels-and-keys/src/waves.zig [waves.zig]
<<< @/code/projects/gfx/steps/50-panels-and-keys/src/window.zig [window.zig]
<<< @/code/projects/gfx/steps/50-panels-and-keys/src/chart.zig [chart.zig]
<<< @/code/projects/gfx/steps/50-panels-and-keys/src/screen.zig [screen.zig]
<<< @/code/projects/gfx/steps/50-panels-and-keys/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/terminal/50-panels-and-keys) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
