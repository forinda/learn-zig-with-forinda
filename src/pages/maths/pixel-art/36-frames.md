---
title: "Frames"
description: "Pictures one after another: how long each stays, in which order, and how to see the one before while you draw."
group: "Pixel art"
order: 5
step: 36-frames
---

# Frames

Nothing on a screen ever moves. You see a picture, then another one that's a little different, and your head does the rest. Each of these pictures is a **frame**.

In a film there are 24 in a second. With pixel art you need far fewer. A bird that flaps its wings gets by with three:

<play-frames />

## Which frame is it now?

Let each frame stay for a while, say 100 milliseconds. After 730 milliseconds, which of the three do you see?

First, how many have come and gone: $730 / 100$, rounded down, is 7. Then, since there are only three, start again after each third one. That's the rest of a division, `%`:

$$
7 \bmod 3 = 1
$$

So it's the one with number 1, and that's the second, as we count from 0.

Notice what the program *doesn't* do. It doesn't count up a frame each time it draws. If it did, the bird would flap faster on a faster computer. It looks at the **clock** and asks what should be there right now. If the computer was busy for a moment, a frame is left out, and nothing else happens.

## There and back

Play the three in a circle, and the wing goes up, along, down, and then **jumps** up again. That looks wrong. The way back is missing.

You could draw it. But the way back is the same frame as on the way there. So go through them and back again:

| Shown | 0 | 1 | 2 | 3 | 4 | 5 | 6 |
|---|---|---|---|---|---|---|---|
| Frame | 0 | 1 | 2 | 1 | 0 | 1 | 2 |

After how many does it repeat? Not after six. The first and the last frame come only once on each trip, or the wing would stop for a moment at the top and at the bottom. So with $n$ frames, a trip is

$$
2 \cdot (n - 1)
$$

long, and for three frames that's 4. On the first half of the trip the frame is just the place $i$ in it. On the second half, count from the other end: $4 - i$. It's always the **smaller** of the two, so one `@min` is enough.

## Onion skin

The hard part of drawing frames is that the next one must fit the last one. The eye should stay where it is, and the wing should go on just a little.

People who draw films on paper use thin paper, and see the last drawing through it. It's called onion skin, because that's thin as well. We have what we need for it: a colour that [covers only a part](/maths/colour/26-see-through-colours). Wherever your frame is still empty, the one before shines through, at 30%.

## One tall sheet

Where do the frames live? You could make a list of sprites. But then undo has to know about frames, and so does everything that comes later, like saving.

Here's a lazier way. All frames are on **one** tall sprite, one below the other. With 16 rows in each, frame 0 has the rows 0 to 15, frame 1 the rows 16 to 31, and so on. As the rows are one after another in memory, a frame is just a piece of the list. So a frame is a sprite too, a window onto the sheet. Paint in the window, and you've painted on the sheet.

The history from the last step now simply gets the whole sheet. Undo works across all frames, and `history.zig` stays as it is, down to the last letter. The editor only has to go to the frame where something changed, so that you see it.

::: tip Try it
Four frames, there and back. Write down the first eight that you see. How many are there before it repeats?
:::

## In the project

Which frame, from the clock:

<<< @/code/projects/gfx/steps/36-frames/src/film.zig#when

And the tall sheet with its windows:

<<< @/code/projects/gfx/steps/36-frames/src/film.zig#film

In the editor, `,` and `.` go from frame to frame, and `n` goes to the next one and makes it a copy of this one. That's how most frames begin: copy, then change what moves. The small picture beside it always runs, so you see the film while you draw it.

<<< @/code/projects/gfx/steps/36-frames/src/editor.zig#editor

The bird has a file of its own:

<<< @/code/projects/gfx/steps/36-frames/src/bird.zig#bird

```text
$ zig build run
…
milliseconds        0  100  200  300  400  500  600  700  800
round               1    2    3    1    2    3    1    2    3
back_and_forth      1    2    3    2    1    2    3    2    1
```

```sh
zig build run -- bird   # the editor with the bird in it. Give it a longer beak!
zig build run -- draw   # the editor with eight empty frames
zig build run -- move   # the bird flies across the screen, and Ctrl+C stops it
```

When it flies, two clocks are running. One is for the wings, and one is for the way:

<<< @/code/projects/gfx/steps/36-frames/src/main.zig#move

<<< @/code/projects/gfx/steps/36-frames/src/film.zig#test

`film.zig` and `bird.zig` are new in this step, and `editor.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/36-frames`.

::: code-group
<<< @/code/projects/gfx/steps/36-frames/src/film.zig [film.zig]
<<< @/code/projects/gfx/steps/36-frames/src/bird.zig [bird.zig]
<<< @/code/projects/gfx/steps/36-frames/src/editor.zig [editor.zig]
<<< @/code/projects/gfx/steps/36-frames/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/pixel-art/36-frames) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
