---
title: "Progress bars"
description: "A bar that moves in eighths of a character, and an honest answer to the question how much longer it takes."
group: "Terminal"
order: 4
step: 48-progress-bars
---

# Progress bars

A program works for a minute and says nothing. Is it still running? Is it stuck? Should you wait, or get a coffee? A bar answers all of it with one line. And there's more maths in that line than you'd think.

## One line, over and over

A normal line of text ends with `\n`, and then it scrolls up and stays as it is. For a bar, we only go **back to the start** of the line, with `\r`, and write over what was there. If the new text is shorter, the end of the old one would remain. So we finish with `\x1b[K`, which means: clear the rest of this line.

## Eighths

A bar of 30 characters has 30 places where it can end. In a job of ten minutes, it then moves once in 20 seconds, and in between it looks dead.

But there are blocks of every width: `▏▎▍▌▋▊▉█`, from one eighth to a whole one. So the last character can say more:

<play-bar />

A bar of 30 characters now has 240 steps. Take the part that's done, times 240, and round **down**. Why down? Because a full bar is a promise. At 99.9 % it mustn't look finished.

## How much longer?

That's what everyone really wants to know. If you know how much is left, and how fast it goes, it's one division:

$$
\text{time left} = \frac{\text{what's left}}{\text{speed}}
$$

But which speed? The one of the last moment trembles, and the time jumps from ten seconds to a minute and back. The average since the start is calm, but if the network gets slower halfway, it believes in the good old times for far too long.

What you want lies in between: an average that slowly **forgets**. You already know how. In [Easing](/maths/motion/19-easing), something followed a goal, and after a fixed time it had half of the way behind it. The speed we show follows the speed we measure in just that way:

<play-left />

Set *Half* to 0, and the time left trembles so much that it's useless. At 20, it takes for ever to notice that things got slower. About 3 seconds is a good choice.

Even then it can only say: *if it goes on like this*. Nobody knows more than that. And if you don't know how much there is to do, then be honest, and don't show a bar. A small wheel that turns, a **spinner**, says all there is to say: I'm alive.

::: tip Try it
A copy has done 300 of 900 MB. The speed was 20 MB in a second so far, and has just dropped to 10. What does each of the three ways say about the time left: the last moment, the average since the start, and one that's halfway between?
:::

## Into a file

`\r` and `\x1b[K` only make sense in a terminal. In a file, you'd find a thousand bars, one after another. There, a line for each tenth is better, and it's what people like to see in the log of a build server.

And there are two ways out of a program: **stdout** for the result, and **stderr** for all the talk around it. The bar goes to stderr. So if you send the result to a file, you still see the bar, and there's none in the file.

## In the project

The bar:

<<< @/code/projects/gfx/steps/48-progress-bars/src/progress.zig#bar

The speed that forgets:

<<< @/code/projects/gfx/steps/48-progress-bars/src/progress.zig#speed

And the whole line, or the notes for a file:

<<< @/code/projects/gfx/steps/48-progress-bars/src/progress.zig#progress

```text
$ zig build run
                              ▏  0.0%
▎                             ▏  1.0%
████████████▌                 ▏ 42.0%
████████████▋                 ▏ 42.3%
█████████████████████████████▊▏ 99.5%
██████████████████████████████▏100.0%
```

Now for something useful. `sum` works out the SHA-256 sum of a file. With that you can check if a large download arrived without a mistake. Your system has such a program, `sha256sum`, but it says nothing while it works. Ours does:

<<< @/code/projects/gfx/steps/48-progress-bars/src/main.zig#sum

```sh
zig build run -- sum big.iso              # with a bar
zig build run -- sum big.iso > sums.txt   # the bar in the terminal, and the sum in the file
zig build run -- move                     # pretends to work, and Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/48-progress-bars/src/progress.zig#spinner

<<< @/code/projects/gfx/steps/48-progress-bars/src/main.zig#move

<<< @/code/projects/gfx/steps/48-progress-bars/src/progress.zig#test

`progress.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/48-progress-bars`.

::: code-group
<<< @/code/projects/gfx/steps/48-progress-bars/src/progress.zig [progress.zig]
<<< @/code/projects/gfx/steps/48-progress-bars/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/terminal/48-progress-bars) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
