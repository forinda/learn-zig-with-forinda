---
title: "Undo"
description: "Go back and forth through everything you've drawn: a list of small changes instead of a pile of pictures."
group: "Pixel art"
order: 4
step: 35-undo
---

# Undo

Pour paint into the wrong corner, and everything is blue. In a program without undo you now draw it all again. In one with undo you press a key, and laugh.

It does more than repair mistakes. If you know that you can always go back, you dare to try something. So let's build it.

## Pictures or changes?

The first idea: keep a copy of the picture after each step. That works, and it's simple. But you set a single pixel in a picture of 64 × 64, and the copy has 4096 of them. After a hundred steps you've kept 400,000 pixels, and nearly all of them are the same.

The second idea: keep only **what changed**. For each pixel that's a tiny note with three things:

| pixel | before | after |
|---|---|---|
| 135 | `.` | `r` |

"Pixel 135 was clear, and now it's red." With `after` you can do the step again, and with `before` you can take it back. You need both. If the note said only "it's red now", nobody would know what was there before.

A step can have many of these notes. The bucket paints 40 pixels at once, and you want all 40 back with one key.

## Back and forth

All the notes stand in one long list, and beside it there's a number, how many steps are **done**.

- **Undo:** take the last step that's done, put back each `before`, and the number goes down by one.
- **Redo:** take the next step, put in each `after`, and the number goes up by one.

Nothing is ever deleted when you go back. The step is still there, only undone:

<play-undo />

But what if you go back two steps, and then paint something new? The two undone steps came from a picture that doesn't exist any more. If you put them in now, you'd get a mess. So they're **cut off**, and the new step takes their place. Nearly every program does it this way.

## What is one step?

With the pen down you go over twenty pixels. Is that twenty steps? It would be twenty times the undo key for one line. So everything from putting the pen down to lifting it is **one** step. A step is what *you* did, and not what the program did.

The editor finds the changes in a lazy way. It keeps the picture as it was after the last step. After each key it compares the two. If something is different, that's a new step. So no tool has to know that there's such a thing as undo: not the bucket, not the mirror, and not the tool that you'll add tomorrow.

::: tip Try it
You make five steps, undo three of them, and paint one pixel. How many steps are there now, and how many times can you press redo?
:::

## In the project

<<< @/code/projects/gfx/steps/35-undo/src/history.zig#history

The changes of all steps are in one list, and `ends` says where each step ends. That's less work than a list of lists, and there's less that can go wrong when memory is freed.

In the editor, `press` now has three parts: undo and redo, what the key does, and then the look at what changed:

<<< @/code/projects/gfx/steps/35-undo/src/editor.zig#editor

`zig build run` types the house from the last step again, and counts:

```text
$ zig build run
a house of 7 steps and 126 changes

to keep them    16 x 16   64 x 64
as pictures        1792     28672  bytes
as changes         1064      1064  bytes
…
```

The third column is the same house on a sheet of 64 × 64. The copies grow with the sheet, and the changes don't care.

```sh
zig build run -- draw   # the editor, now with u and r
zig build run -- move   # back and forth through the house, and Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/35-undo/src/main.zig#move

### Testing with chance

There are so many ways to combine tools, the pen, the mirror and undo that nobody can think of all of them. So one test doesn't even try. It types **200 random keys**, and then goes all the way back. The picture has to be empty. Then all the way forth, and it has to be the same as before. And that 50 times:

<<< @/code/projects/gfx/steps/35-undo/src/editor.zig#test

A test like that doesn't know what the right picture is. It only knows a rule that has to hold for **every** picture. Such a rule is worth a lot, and undo has one of the nicest there is.

`history.zig` is new in this step, and `editor.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/35-undo`.

::: code-group
<<< @/code/projects/gfx/steps/35-undo/src/history.zig [history.zig]
<<< @/code/projects/gfx/steps/35-undo/src/editor.zig [editor.zig]
<<< @/code/projects/gfx/steps/35-undo/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/pixel-art/35-undo) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
