---
title: "Progress bars"
description: "Check your understanding of eighths of a character, a speed that forgets, and where a bar belongs."
group: "Terminal"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 48-progress-bars
competency: "I can show how far a long job is and how long it still takes, in a terminal and in a log"
---

# Progress bars

**Read first:** [Progress bars](/maths/terminal/48-progress-bars) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz How does a bar stay in the same line?
- [ ] It clears the whole screen each time
- [x] `\r` goes back to the start of the line, and the new text is written over the old one
- [ ] It's drawn only once
- [ ] `\n` goes up one line

At the end comes `\x1b[K`, in case the old text was longer.
:::

::: quiz Why is the length of the bar rounded down?
- [ ] It's faster
- [ ] There's no block for seven eighths
- [ ] So that it's a whole number
- [x] It must only look full when the job is really done

A bar that's full while the program still works makes you think it's stuck.
:::

::: quiz What's wrong with the average speed since the start?
- [x] When the speed changes, it takes far too long to notice
- [ ] It trembles too much
- [ ] It can't be worked out
- [ ] It's always too low

All the old measurements count as much as the new ones. After ten minutes, a single second changes nearly nothing.
:::

::: quiz Why does the bar go to stderr?
- [ ] Because it's an error
- [ ] stdout can't do colours
- [x] So that the result can go to a file or another program, without the bar in it
- [ ] stderr is faster

stdout is for what the program is there for, and stderr for everything around it.
:::

## Predict

```zig
var speed: Speed = .{};
speed.add(80, 1);
for (0..6) |_| speed.add(0, 1);
std.debug.print("{d:.0}\n", .{speed.now.?});
```

The half-life is 3 seconds.

::: quiz What does it print?
- [ ] `0`
- [ ] `11`
- [x] `20`
- [ ] `40`

Six seconds are two half-lives. From 80 to 40, and from 40 to 20.
:::

## Fix it

```zig
pub fn left(progress: Progress) ?f32 {
    const rest: f32 = @floatFromInt(progress.total -| progress.done);
    return rest / progress.speed.now.?;
}
```

```text
error: 'progress.test.the time that's left' terminated with signal ABRT with stderr:
panic: attempt to use null value
```

::: quiz It works in the middle of a job. But the program crashes at the very start. Why?
- [ ] `total` is still 0
- [x] Nothing has been measured yet, so there's no speed, and `.?` insists that there is one
- [ ] `-|` gives a negative number
- [ ] `rest` is too large for `f32`

At the start, nobody can know how long it takes. So `null` is the honest answer, and the line leaves the time out.
:::

## Build it

### Exercise

Several jobs at once: three files are read one after another in small pieces, in turns, and each has a bar of its own, with one for all of them below. Draw all four, then go up again with `\x1b[4A`, and draw over them.

Tests first: the bar for all is at the average of the three, counted by size and not by files. A file with 0 bytes is done from the start. And if the output isn't a terminal, there's no `\x1b` in it at all.

```sh
zig build test --summary all
```

## Stretch

The ring has 180 × 60 points, however large it is. With 200 columns, it gets holes. How many points does it need, so that no letter is left out? And can you find it out without trying?
