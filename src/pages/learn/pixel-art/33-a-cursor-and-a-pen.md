---
title: "A cursor and a pen"
description: "Check your understanding of keys and what they do, drawing everything anew, and sending only what changed."
group: "Pixel art"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 50
step: 33-a-cursor-and-a-pen
competency: "I can build an editor that's steered with keys, test it by typing, and send the terminal only the cells that changed"
---

# A cursor and a pen

**Read first:** [A cursor and a pen](/maths/pixel-art/33-a-cursor-and-a-pen) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Why does `press` neither read keys nor print anything?
- [ ] Printing isn't possible in raw mode
- [ ] It would be too slow
- [x] So that a test can type keys and look at the picture, without a terminal
- [ ] Because `defer` doesn't work there

What a key does and how it looks are two different things. Kept apart, each can be tested and changed on its own.
:::

::: quiz The editor draws everything anew for each frame. Why isn't that slow?
- [x] It's only drawn into a table in memory, and only what differs goes to the terminal
- [ ] Terminals skip characters that haven't changed
- [ ] It's drawn only when a key is pressed
- [ ] It is slow, but nobody notices

Filling a table with 1920 cells takes next to no time. Sending them is what costs.
:::

::: quiz What's in `shown` before the first frame?
- [ ] Spaces
- [ ] The empty colour in each cell
- [ ] The picture that you want to see
- [x] Null: nobody knows what's on the terminal

So every cell differs, and the first frame sends all of them.
:::

::: quiz In raw mode, why do we want Ctrl+C as a key?
- [ ] To copy a part of the picture
- [x] So that the program can put the terminal back before it ends
- [ ] Because raw mode doesn't know Ctrl+C
- [ ] So that you can't quit by accident

Otherwise the program is gone at once, and your terminal stays without a cursor and without echo.
:::

## Predict

```zig
// An empty picture of 4 x 3 pixels, the cursor at the top left, and red on the pen.
try expectTyped("v p>>^p>", "…");
```

::: quiz Which picture comes out?
- [ ] `....` / `rrr.` / `....`
- [x] `..r.` / `rrr.` / `....`
- [ ] `..rr` / `rrr.` / `....`
- [ ] `r...` / `rrr.` / `....`

One down and paint. Then with the pen down two to the right and one up. The last step comes after the pen is lifted.
:::

## Fix it

```zig
for (screen.next, screen.shown, 0..) |cell, shown, i| {
    if (std.meta.eql(shown, cell)) continue;
    // … write the cell …
}
```

```text
error: 'screen.test.two equal frames: the second one sends nothing' failed:
       expected 0, found 40
```

::: quiz The picture is right, but every frame sends everything. What's missing?
- [ ] `screen.clear` has to go
- [ ] The two tables should be compared as a whole first
- [ ] The terminal's cursor has to be moved for each cell
- [x] After writing a cell, it has to be noted in `shown`, and for that the loop needs a pointer: `*shown`

`shown` stays null for ever, so every cell looks new in every frame.
:::

## Build it

### Exercise

A row of keys is a drawing, so a drawing can be **recorded**. Write down each key that's pressed in the editor. With `r` it plays the whole recording again from an empty picture, ten keys in a second, and with any other key you're back at drawing.

Tests first: playing a recording gives the same picture as before, `r` itself isn't in the recording, and a recording of 0 keys gives an empty picture.

```sh
zig build test --summary all
```

## Stretch

Sprites for a whole team: write a function that takes a palette and a mark, and returns a palette with another colour for that mark. Then let five riders pass, each in another jersey, and with the [hues](/maths/colour/25-lightness-strength-and-hue) spread evenly round the circle.
