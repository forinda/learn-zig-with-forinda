---
title: "Filled triangles"
description: "Check your understanding of filling triangles: the box, the three shares, mixed colours, and shared edges."
group: "Drawing"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 28-filled-triangles
competency: "I can fill triangles, run their corners' colours into each other, and join them without gaps"
---

# Filled triangles

**Read first:** [Filled triangles](/maths/drawing/28-filled-triangles) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Why are nearly all 3D things made of triangles?
- [ ] They're the smallest shape
- [x] Three points are always flat, and every shape can be cut into triangles
- [ ] Circles can't be drawn on pixels
- [ ] They use less memory than a square

Four points needn't lie on one flat sheet. Three always do.
:::

::: quiz A pixel lies exactly on corner B. What are its shares of A, B and C?
- [ ] 1, 0, 1
- [ ] A third each
- [x] 0, 1, 0
- [ ] 0.5, 0, 0.5

There it's all B. The triangle across from B fills the whole one, and the other two are flat.
:::

::: quiz Two shares are 0.25 and 0.35. What's the third?
- [ ] 0.6
- [x] 0.4
- [ ] 0.3
- [ ] That depends on the triangle

The three small triangles fill the large one, so the shares are always 1 together.
:::

::: quiz Why does the fill look only at the box around the triangle?
- [x] No pixel outside of it can be inside the triangle
- [ ] The colours would be wrong outside
- [ ] To leave out half of the pixels, always
- [ ] So that edges are drawn only once

It doesn't change the picture, it only saves work. For a small triangle in a large picture, it saves nearly all of it.
:::

## Predict

```zig
const flat = [_]Corner{ plain(1, 1), plain(4, 4), plain(7, 7) };
fill.triangle(picture, flat[0], flat[1], flat[2]);
```

::: quiz What does it draw?
- [ ] A line with 7 pixels
- [ ] Three pixels
- [x] Nothing
- [ ] It crashes, because it divides by 0

The three points are on one line, so the area is 0, and the function returns before it divides by it.
:::

## Fix it

```zig
fn inside(area: i64) bool {
    return area >= 0;
}
```

```text
error: 'fill.test.two triangles make a square: no gap, and no pixel twice' failed:
       expected 100, found 121
```

::: quiz Two triangles should make 10 × 10 pixels. Where do 21 more come from?
- [x] Every edge counts as inside, so the right and the bottom edge of the square are drawn too, and the diagonal even twice
- [ ] The box is one pixel too large
- [ ] The second triangle goes round the wrong way
- [ ] The areas are twice as large as they should be

It draws 11 × 11 = 121. The next square to the right would draw its left edge on top of this one's right edge. An edge must belong to only one triangle: the one that has it on its left, or at its top.
:::

## Build it

### Exercise

A map with mountains. Make a grid of 20 × 15 points, and give each a height, from a few waves added together or from chance. Cut each square into two triangles. Now colour each corner by its height: deep blue, sand, green, grey, white. Save it as a large picture. Then draw only the triangles' edges on top, and you'll see how it's made. Tests first: with a
see-through colour, no pixel is covered twice, every pixel in the map is covered once, and a point halfway between two corners has the height between them.

```sh
zig build test --summary all
```

## Stretch

Go back to the star from [Lines on pixels](/maths/drawing/27-lines-on-pixels). Each point is joined to the one with twice its number. Try three times, four times, five times, and count the petals. Then try 2.0, 2.01, 2.02 and so on, and save a picture for each. ImageMagick turns them into a film: `magick -delay 4 star-*.ppm star.gif`.
