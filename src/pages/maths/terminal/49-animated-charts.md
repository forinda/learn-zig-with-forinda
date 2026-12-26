---
title: "Animated charts"
description: "Lines, bars and sparks in the terminal, with round numbers on the axis, and numbers that keep coming."
group: "Terminal"
order: 5
step: 49-animated-charts
---

# Animated charts

A list of a hundred numbers says nothing. The same numbers as a line, and you see at once: it rises, it trembles, and there was a jump. You have all the tools for it. Thin lines from [Braille dots](/maths/terminal/46-braille-dots), bars in eighths from [Progress bars](/maths/terminal/48-progress-bars), and colours. What's missing are three ideas: round numbers, a ring, and gliding.

## Which numbers go on the axis?

The numbers go from 13 to 87, and you want about five steps. So divide: (87 − 13) / 5 = 14.8. The axis then says 13, 27.8, 42.6, 57.4, 72.2, 87. That's correct, and nobody can read it.

People like steps of **1, 2 or 5**, and those with zeros behind them: 10, 20, 50, or 0.1, 0.2, 0.5. So find the next of them:

1. Which power of ten is just below 14.8? That's 10. The logarithm tells you: $\log_{10} 14.8 = 1.17$, rounded down it's 1, and $10^1 = 10$.
2. 1 × 10 is too small, and 2 × 10 = 20 is enough. The step is 20.
3. The axis begins at a multiple of 20 and ends at one. From 13 down to 0, and from 87 up to 100.

0, 20, 40, 60, 80, 100. Now a glance is enough.

<play-axis />

## The last sixty numbers

A chart of a running program gets a new number every moment. You only want to see the last sixty, say. Throwing away the first of a list and moving all others up by one is a lot of work for a single number.

Leave them where they are! Put the new one in the place of the **oldest**. When you get to the end of the list, go on at the start, as on the face of a clock. The place is the remainder: number 61 goes to 61 mod 60 = 1. That's a **ring**.

<play-stream />

Only for drawing do you need the right order. Begin at the oldest, which is the place right after the newest.

## Gliding

New numbers, and the bars jump to other heights. If they all jump at once, your eye has nothing to hold on to: which one was that before? If they **glide**, you see each go its way. It takes a quarter of a second, and it's not decoration.

<play-heights />

It's the same line of code as for the [speed](/maths/terminal/48-progress-bars) of a job: a part of what's left, in each frame. The axis glides, too. If a large number arrives, the chart doesn't jump to a new scale, it zooms out.

::: tip Try it
The numbers go from 0.12 to 0.31, with about five steps. Which step comes out, and where does the axis begin and end? Work it out, then check it in the test of the project.
:::

## In the project

The ring. It gets its size while compiling, so it needs no memory from anywhere:

<<< @/code/projects/gfx/steps/49-animated-charts/src/chart.zig#ring

The axis:

<<< @/code/projects/gfx/steps/49-animated-charts/src/chart.zig#axis

A line, with its numbers on the left:

<<< @/code/projects/gfx/steps/49-animated-charts/src/chart.zig#line

And the bars. A **spark** is the smallest chart of all, one character for each number. It fits into any line of text:

<<< @/code/projects/gfx/steps/49-animated-charts/src/chart.zig#bars

```text
$ zig build run
     20 ┤⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣀⣀⠤⠤⠤⠤⠤⢄⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
     15 ┤⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⣀⠔⠊⠉⠀⠀⠀⠀⠀⠀⠀⠀⠈⠒⢄⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
        │⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡠⠔⠉⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠢⢄⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
     10 ┤⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡠⠔⠉⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠑⠢⡀⠀⠀⠀⠀⠀⠀⠀⠀
        │⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⡠⠔⠉⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠢⢄⠀⠀⠀⠀⠀⠀
      5 ┤⠀⠀⠀⠀⠀⠀⠀⣀⠔⠉⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠑⢄⡀⠀⠀⠀
        │⠀⠀⢀⣀⣀⠤⠊⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⠑⠢⢄
      0 ┤⠉⠉⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
     -5 ┤⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀

                ▂▂▂ ▇▇▇ ▆▆▆ ▅▅▅
                ███ ███ ███ ███ ▁▁▁
        ▄▄▄ ▂▂▂ ███ ███ ███ ███ ███ ▅▅▅ ▃▃▃ ▃▃▃
▇▇▇ ▇▇▇ ███ ███ ███ ███ ███ ███ ███ ███ ███ ███
███ ███ ███ ███ ███ ███ ███ ███ ███ ███ ███ ███
 J   F   M   A   M   J   J   A   S   O   N   D

warm ▁▁▃▄▆▇██▆▅▃▁  rain ▁▁▂▂▇███▄▃▂▂
```

### For numbers of your own

`line` reads numbers from another program, and the chart follows while they come. So it can draw anything that writes numbers, one in each line:

<<< @/code/projects/gfx/steps/49-animated-charts/src/main.zig#live

```sh
seq 100 | zig build run -- line
# On Linux: how much memory is free, twice a second
while sleep 0.5; do awk '/MemAvailable/ {print $2/1e6}' /proc/meminfo; done | zig build run -- line
zig build run -- move   # a line and bars that never stop, until Ctrl+C
```

<<< @/code/projects/gfx/steps/49-animated-charts/src/main.zig#move

<<< @/code/projects/gfx/steps/49-animated-charts/src/chart.zig#test

`chart.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/49-animated-charts`.

::: code-group
<<< @/code/projects/gfx/steps/49-animated-charts/src/chart.zig [chart.zig]
<<< @/code/projects/gfx/steps/49-animated-charts/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/terminal/49-animated-charts) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
