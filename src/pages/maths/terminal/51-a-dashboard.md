---
title: "A dashboard"
description: "Everything in one program: watch a neural network while it learns to paint, steer it with the keys, and follow the log of any other program."
group: "Terminal"
order: 7
step: 51-a-dashboard
---

# A dashboard

This is the last step, and it puts everything together: colours, half blocks, braille dots, progress bars, axes, panels and keys. The result is a program that you'll really use. It shows how a **neural network learns**, live, and you can steer it. And it can follow the **log** of any other program too.

## A network that paints

The network gets a place, two numbers for how far right and how far down. It answers with three numbers: how much red, green and blue. That's all. A picture is what you get when you ask it for every place.

At the start, its weights are chance, and so is its painting. Then we show it one pixel after the other. For each one, it says a colour, we compare that with the right one, and turn every weight a little the way that makes the mistake smaller. How a network finds that way is a story of its own, in [Backpropagation](/projects/neural-network/06-backpropagation). Here we only watch.

How far do we turn the weights each time? That's the **rate**. Press Run, and move the slider while it learns:

<play-painter />

These are the mistakes of the Zig program with the coins, on average for a pixel. All colours are numbers from 0 to 1, and the differences are squared:

| Rate | After 300 rounds | After 1000 rounds |
| ---- | ---------------- | ----------------- |
| 0.003 | 0.00301 | 0.00162 |
| 0.01 | 0.00183 | 0.00120 |
| 0.03 | 0.00179 | 0.00119 |
| 0.1 | 0.00392 | 0.00394 |
| 0.3 | broken in the first round | |

Too low, and it's slow. Too high, and it jumps over the goal again and again. At 0.3, each jump is larger than the one before, until the weights are no numbers any more, but `nan`: "not a number".

And there's a trick that you can find by yourself with the dashboard: after 1000 rounds with 0.03, turn it down to 0.01. Only 20 rounds later, the mistake is no longer 0.00119, but 0.00079. First large steps, then small ones. Large networks are trained like that too.

There's one more surprise. The network has only ever seen 32 × 24 pixels. But you can ask it for **any** place, also between two pixels. So the dashboard lets it paint as large as the panel is.

## Learning and drawing at the same time

One round takes a few milliseconds, and there are 5000. If the program did them all first and drew then, you'd look at an empty screen and no key would work. If it drew after every pixel, it would mostly draw.

So each frame gets a **budget**: learn for 20 milliseconds, and then stop, wherever you are. Look for keys, draw, and go on. On a fast computer, there are more rounds in a frame, and it's just as smooth.

## The whole story in little room

[Animated charts](/maths/terminal/49-animated-charts) kept the last numbers in a ring and forgot the old ones. Here we want to see everything from the first round on. But 5000 numbers don't fit into 40 columns, and a program that runs for a week has millions.

The trick: keep 256 numbers. When they're full, make **one out of two and two**, their average. Now half of the places are free, and from now on each new number is an average of two. When it's full again, of four, and so on. It never needs more room, and the chart always begins at the beginning.

<play-record />

## An axis of tens

There's a problem with a mistake that shrinks. It falls from 0.04 to 0.004 quickly, and then to 0.0004 slowly. On a plain axis, the first part fills the chart, and everything after it lies flat on the ground, although it still gets ten times better.

What we want is an axis on which **the same way down always means a tenth**. For that we need a new tool, the **logarithm**. It answers a question: *10 to the power of what gives this number?*

- $\log_{10} 100 = 2$, since $10^2 = 100$.
- $\log_{10} 1 = 0$, since $10^0 = 1$.
- $\log_{10} 0.01 = -2$, since $10^{-2} = 0.01$.

A tenth is always 1 less, wherever you are. For 0.04, 0.004 and 0.0004, the logarithms are −1.40, −2.40 and −3.40. The steps are all the same. So take the logarithm of every number, draw those, and write the real numbers on the axis.

<play-tens />

A curve that halves again and again is a straight line there. But there's no logarithm of 0, nor of numbers below it. So the program goes back to a plain axis if there's one of those.

::: tip Try it
The mistake is 0.02 at first, then 0.002, and then 0.001. How far down does the curve go for each of the two steps on an axis of tens? ($\log_{10} 2 \approx 0.30$) How far would it go on a plain one, if the whole axis from 0 to 0.02 is 10 lines high?
:::

## When it crashes

`defer` puts the terminal back when the app ends, also after an error. But if the program does something impossible, such as index 99 in a list of 2, Zig stops it on the spot, and no `defer` runs. Then the keys stay invisible, the cursor is gone, and the message about the mistake was on the screen that just vanished.

So we give Zig a function of our own for this case. It puts the terminal back, and only then it lets Zig print its message. `zig build run -- crash` makes such a mistake on purpose after two seconds, so you can see for yourself.

One thing is left that no program can help with: if someone ends it from the outside with `kill -9`, it can't do anything any more. Then type `reset` and press Enter, even if you can't see it.

## In the project

The network. `@Vector` calculates with many numbers at once, which makes it fast enough to watch:

<<< @/code/projects/gfx/steps/51-a-dashboard/src/painter.zig#net

<<< @/code/projects/gfx/steps/51-a-dashboard/src/painter.zig#lesson

The record that never grows, and the axis of tens:

<<< @/code/projects/gfx/steps/51-a-dashboard/src/record.zig#record

<<< @/code/projects/gfx/steps/51-a-dashboard/src/chart.zig#axis

A log grows while we read it. So the last line can be half finished, and then we leave it for the next time:

<<< @/code/projects/gfx/steps/51-a-dashboard/src/follow.zig#follow

Which number in a line? The one after a word that you choose, or else the last one:

<<< @/code/projects/gfx/steps/51-a-dashboard/src/follow.zig#number

Now the dashboard. The chart stays the longest when the window gets small:

<<< @/code/projects/gfx/steps/51-a-dashboard/src/dashboard.zig#layout

Learning has a budget, and the keys steer it:

<<< @/code/projects/gfx/steps/51-a-dashboard/src/dashboard.zig#training

<<< @/code/projects/gfx/steps/51-a-dashboard/src/dashboard.zig#draw

The same panels show a log. There's less to steer, and so there are fewer keys:

<<< @/code/projects/gfx/steps/51-a-dashboard/src/dashboard.zig#watching

One function runs both. All it asks of an app is that it has `press`, `step`, `draw` and `done`:

<<< @/code/projects/gfx/steps/51-a-dashboard/src/main.zig#run

And the net below it:

<<< @/code/projects/gfx/steps/51-a-dashboard/src/main.zig#panic

`zig build run` learns for 300 rounds and prints the result, even without colours:

```text
$ zig build run
┌─ the goal ───────────────────────────┐┏━ what the network paints ━━━━━━━━━━━━┓
│    ............................      │┃    ............................      ┃
│    ..:!c!!:....:::....:!!!!:...      │┃    ..:!!!!:....:::....:!!!::. .      ┃
│    ..!cccc!....:::....!!!!!!...      │┃    ..!cccc:....:::...:!c!!!!.        ┃
│    ..:!c!!:...........!!!!!:...      │┃    ..:!!!!........ ...:!!!!:.        ┃
│    .......:!c!:.........::.....      │┃    ........!!!:.. .........          ┃
│    .......!cccc:..:!!!!:.......      │┃    .......!ccc!. ..:!!!:..  .        ┃
│    .......:!!!:...:!!!!:.......      │┃    .......:!!!:...:!!!!:. .....      ┃
│    .:!ccc!.........::::....:::.      │┃    .:!ccc!:........::::....:::.      ┃
│    .ccccc!:..::::.!!:..........      │┃    .!cccc!:..::::::!:..........      ┃
│    .:ccc!!...::::!cc!.....!!!..      │┃    .:!ccc!...:::::cc!.....:!!..      ┃
│    ...::..................:::..      │┃    ...:::.................:!:..      ┃
└──────────────────────────────────────┘┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
┌─ how wrong, in tens ─────────────────────────┐┌─ learning ───────────────────┐
│        │⡆⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀││█▌                          6%│
│   0.02 ┤⢣⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀││wrong  0.00179                │
│        │⠘⡄⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀││rate   0.03                   │
│   0.01 ┤⠀⢱⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀││round  300 of 5000            │
│  0.005 ┤⠀⠀⠱⣄⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀││                              │
│        │⠀⠀⠀⠈⠑⠲⠤⣀⣀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀││                              │
│        │⠀⠀⠀⠀⠀⠀⠀⠀⠉⠉⠛⠒⠖⠴⠤⠤⣄⣀⣀⣀⣀⡀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀││                              │
│  0.002 ┤⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠁⠉⠉⠉⠉⠉⠋⠙⠒⠒⠒⠒⠒⠲⠶⠤⠦││                              │
└──────────────────────────────────────────────┘└──────────────────────────────┘
space pause  up/down rate  n next  r again  l scale  q quit
```

```sh
zig build run -- train             # space, arrows, n, r, l and q
zig build run -- train my.ppm      # with a photo of your own
zig build run -- watch my.log loss # any log that has "loss" and a number in its lines
zig build run -- move              # one picture after the other, and Ctrl+C stops it
zig build run -- crash             # a mistake on purpose
```

For `watch`, start the other program in a second window and let it write into a file, such as `./train > my.log`. Some programs only write when they have a lot to say. If nothing comes for a long time, look for `flush`, as in [A cursor and a pen](/maths/pixel-art/33-a-cursor-and-a-pen).

<<< @/code/projects/gfx/steps/51-a-dashboard/src/main.zig#move

<<< @/code/projects/gfx/steps/51-a-dashboard/src/dashboard.zig#test

`painter.zig`, `record.zig`, `follow.zig` and `dashboard.zig` are new in this step, and `chart.zig`, `screen.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/51-a-dashboard`.

::: code-group
<<< @/code/projects/gfx/steps/51-a-dashboard/src/painter.zig [painter.zig]
<<< @/code/projects/gfx/steps/51-a-dashboard/src/record.zig [record.zig]
<<< @/code/projects/gfx/steps/51-a-dashboard/src/follow.zig [follow.zig]
<<< @/code/projects/gfx/steps/51-a-dashboard/src/dashboard.zig [dashboard.zig]
<<< @/code/projects/gfx/steps/51-a-dashboard/src/chart.zig [chart.zig]
<<< @/code/projects/gfx/steps/51-a-dashboard/src/screen.zig [screen.zig]
<<< @/code/projects/gfx/steps/51-a-dashboard/src/main.zig [main.zig]
:::

### That was all of it

It began with the distance between two points. Since then you've turned vectors, let balls bounce, drawn a road in 3D, built an editor for pixel art, found the coins in a photo, and now a network learns to paint in your terminal. All of it is your own code, without a single library. If you want to know what happens inside of the network, go on with [A neuron](/projects/neural-network/01-a-neuron).

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/terminal/51-a-dashboard) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
