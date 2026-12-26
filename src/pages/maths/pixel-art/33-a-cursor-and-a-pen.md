---
title: "A cursor and a pen"
description: "Steer a pen with the arrow keys, keep what a key does apart from how it looks, and send the terminal only what changed."
group: "Pixel art"
order: 2
step: 33-a-cursor-and-a-pen
---

# A cursor and a pen

Typing a sprite as text works, but it's no fun. You want to **draw**: move about in the picture, put the pen down, pick a colour, and see it at once.

That needs three things. The program has to hear each key as it's pressed. It has to know what the key means. And it has to show the result, so fast that you never notice.

## One key at a time

Normally a terminal collects a whole line and hands it over when you press Enter. For an editor it has to be in **raw mode**, where each key comes at once. The course has a page about that, [Reading keys](/guide/terminal-game/36-reading-keys), and we take its `keys.zig` as it is, with one line more.

That line is about Ctrl+C. Normally it ends the program on the spot, and then nobody puts the terminal back as it was. So we ask for it as a key like any other, and end the editor ourselves.

## What a key does

Here's all that the editor has to remember: the picture, where the cursor is, which colour is on the pen, and whether the pen is down.

| Key | What it does |
|---|---|
| arrows | the cursor goes one pixel on, but never over the edge |
| space | paints the pixel under the cursor |
| `p` | puts the pen down, or lifts it. While it's down, it paints wherever the cursor goes |
| `1` to `9` | picks a colour from the palette, and `0` is "nothing" |
| `i` | takes the colour that's under the cursor |
| `q` | quits |

A function `press` takes a key and changes those few things. **It doesn't print anything, and it doesn't read anything.** That sounds like a detail, and it's the most important decision in the whole editor. A drawing is now nothing but a row of keys, so a test can type:

```zig
try expectTyped("p>>vvp>", "rrr.\n..r.\n..r.\n");
```

Pen down, two to the right, two down, pen up, one to the right. And that's the picture that has to come out.

## Send only what changed

After each key, the screen has to be right again. The simple way is to send everything: 80 × 24 characters, with their colours. That's 16,000 bytes for one pixel. In a window on your own computer it may work. Over a slow connection it flickers and lags.

But when the cursor moves on by one, nearly nothing changes:

<play-pen />

So the program keeps **two** tables of the screen. One holds what the terminal shows right now, and the other what it should show. Go through both, cell by cell. Where they're equal, there's nothing to do. Where they differ, move the terminal's cursor there, write the new character, and note it down.

Now the rest of the program can be as lazy as it likes. For each frame it draws **everything** anew into the second table, without a thought about what's different. Comparing takes care of that. Most programs that draw work this way, also in the browser.

::: tip Try it
The pen is down, and the cursor moves one to the right onto a pixel that already has the same colour. How many pixels of the picture look different after that?
:::

## In the project

The editor, without a single line about terminals:

<<< @/code/projects/gfx/steps/33-a-cursor-and-a-pen/src/editor.zig#editor

The two tables, and `flush`, which compares them. A cell is either a character or two small pixels:

<<< @/code/projects/gfx/steps/33-a-cursor-and-a-pen/src/screen.zig#screen

It also saves messages on the way: if two changed cells are side by side, the terminal's cursor is already in the right place, and if the colour is the same, it isn't sent again.

The picture is drawn with two characters for each pixel, so that you can hit them, and once more beside it at its real size. Clear pixels are chequered, as in most programs for pictures:

<<< @/code/projects/gfx/steps/33-a-cursor-and-a-pen/src/editor.zig#draw

And the loop ties it together. `defer` puts everything back, whichever way it ends:

<<< @/code/projects/gfx/steps/33-a-cursor-and-a-pen/src/main.zig#edit

Start it, in a window with at least 80 × 24 characters:

```sh
zig build run -- draw
```

Draw something! It isn't saved yet, that comes in a later step. Without `draw`, the program counts what it sends:

```text
$ zig build run
                  cells  bytes
the first frame    1920  16210
nothing pressed       0      0
one to the right      4     85
the pen goes down     7    137
```

From 16,210 bytes down to 85. And if you'd rather watch:

```sh
zig build run -- move   # a heart draws itself, and Ctrl+C stops it
```

<<< @/code/projects/gfx/steps/33-a-cursor-and-a-pen/src/main.zig#move

<<< @/code/projects/gfx/steps/33-a-cursor-and-a-pen/src/editor.zig#test

`keys.zig`, `screen.zig` and `editor.zig` are new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/gfx/steps/33-a-cursor-and-a-pen`.

::: code-group
<<< @/code/projects/gfx/steps/33-a-cursor-and-a-pen/src/editor.zig [editor.zig]
<<< @/code/projects/gfx/steps/33-a-cursor-and-a-pen/src/screen.zig [screen.zig]
<<< @/code/projects/gfx/steps/33-a-cursor-and-a-pen/src/keys.zig [keys.zig]
<<< @/code/projects/gfx/steps/33-a-cursor-and-a-pen/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/pixel-art/33-a-cursor-and-a-pen) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
