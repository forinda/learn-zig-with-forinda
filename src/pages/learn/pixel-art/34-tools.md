---
title: "Tools"
description: "Check your understanding of circles with whole numbers, the bucket of paint, the mirror, and shapes that you see before they're painted."
group: "Pixel art"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 50
step: 34-tools
competency: "I can draw circles with whole numbers, fill any shape without the paint running out, and draw in a mirror"
---

# Tools

**Read first:** [Tools](/maths/pixel-art/34-tools) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz The circle is drawn an eighth of the way round. Where does the rest come from?
- [ ] The loop runs eight times
- [x] From swapping `x` and `y`, and turning their signs round
- [ ] From lines between the pixels
- [ ] It's drawn when you press space

A circle looks the same in a mirror, whichever way you hold it. So each pixel stands for eight.
:::

::: quiz Why does the paint only go left, right, up and down?
- [ ] It's faster
- [ ] A pixel has only four neighbours
- [ ] It looks better
- [x] Slanted lines are only joined at the corners, and the paint would run out between them

With eight neighbours it slips through every slanted line.
:::

::: quiz When is a pixel painted, and why?
- [x] Before it goes onto the pile, so that it can't be put there twice
- [ ] When it's taken from the pile, so that nothing is painted too early
- [ ] At the end, all of them together
- [ ] When its four neighbours are painted

As soon as it's painted, it doesn't have the old colour any more. So its other neighbours leave it alone.
:::

::: quiz A picture is 18 pixels wide. Which column is the mirror picture of column 5?
- [ ] 13
- [x] 12
- [ ] 11
- [ ] 23

18 - 1 - 5 = 12. To check: 5 columns are left of the one, and 5 are right of the other.
:::

## Predict

```zig
// 4 x 3 pixels, red on the pen, the cursor at the top left. `m` is the mirror, `l` a line.
try expectTyped("ml>vv ", "…");
```

::: quiz Which picture comes out?
- [ ] `r...` / `r...` / `.r..`
- [ ] `r..r` / `.rr.` / `.rr.`
- [x] `r..r` / `r..r` / `.rr.`
- [ ] `rrrr` / `.rr.` / `....`

The line goes one along and two down, so it goes aside once, at the end. And the mirror adds the other half.
:::

## Fix it

```zig
pub fn pour(sprite: Sprite, start: Pixel, mark: u8, waiting: []Pixel) void {
    const old = (sprite.at(start) orelse return).*;

    put(sprite, start, mark);
```

::: quiz The first time, the bucket works. Pour the same colour again, and the program crashes: index out of bounds. What's missing?
- [ ] More room in `waiting`
- [ ] A test for the edge of the picture
- [x] `if (old == mark) return;`, because painted pixels look just like those that still have to be painted
- [ ] `old` has to be read again in each round

With more room it would only take longer until it crashes. The pile grows and grows, because no neighbour is ever done.
:::

## Build it

### Exercise

A tool that moves things: `s` starts a selection, as with a box, and space picks up everything inside. Now it hangs on the cursor, and you see it there. With space again, you put it down, and Escape puts it back where it was. What's clear doesn't cover anything, as in [stamping](/maths/pixel-art/32-small-pixels#the-colour-that-isnt-one).

Tests first: moving something and moving it back gives the same picture, a part that's put over the edge is cut off, and Escape changes nothing at all.

```sh
zig build test --summary all
```

## Stretch

Sprites for a whole team: write a function that takes a palette and a mark, and returns a palette with another colour for that mark. Then let five riders pass, each in another jersey, and with the [hues](/maths/colour/25-lightness-strength-and-hue) spread evenly round the circle.
