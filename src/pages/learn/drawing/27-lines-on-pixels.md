---
title: "Lines on pixels"
description: "Check your understanding of pictures as tables, choosing the pixels of a line with whole numbers, and simple picture files."
group: "Drawing"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 27-lines-on-pixels
competency: "I can draw straight lines on pixels with whole numbers, and save a picture that other programs can open"
---

# Lines on pixels

**Read first:** [Lines on pixels](/maths/drawing/27-lines-on-pixels) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz A picture is 10 pixels wide. Where in the list is the pixel in column 4 of row 3?
- [ ] 7
- [ ] 43
- [x] 34
- [ ] 12

Three full rows of 10 come first, and then 4 more: 3 × 10 + 4.
:::

::: quiz A line goes 3 along and 8 down. How many pixels does it have?
- [ ] 3
- [ ] 8
- [x] 9
- [ ] 11

It goes along the longer side, one pixel for each row. From row 0 to row 8 that's 9 rows.
:::

::: quiz When does the pen take a step aside?
- [ ] After every second pixel
- [x] When it owes more than half a pixel
- [ ] When it owes a whole pixel
- [ ] When it's at the end

Then the next row is nearer to the true line than the one it's in.
:::

::: quiz How large is a PPM file with 200 × 100 pixels, without the text at the start?
- [ ] 20,000 bytes
- [x] 60,000 bytes
- [ ] 300 bytes
- [ ] It depends on the picture

200 × 100 × 3. Nothing is packed, so a picture that's all white is just as large as a photo.
:::

## Predict

```zig
var line: Line = .between(.{ .x = 0, .y = 0 }, .{ .x = 3, .y = -1 });
while (line.next()) |p| std.debug.print("{d},{d} ", .{ p.x, p.y });
```

::: quiz What does it print?
- [ ] `0,0 1,0 2,0 3,-1`
- [x] `0,0 1,0 2,-1 3,-1`
- [ ] `0,0 1,-1 2,-1 3,-1`
- [ ] `0,0 1,0 2,1 3,1`

The debts are thirds. After one step it owes 1, and twice that isn't more than 3. After two it owes 2, and that's more than half: up it goes. A minus means upwards, because rows count down.
:::

## Fix it

```zig
line.owed += line.short;
if (line.owed > line.long) {
    line.at = .{ .x = line.at.x + line.aside.x, .y = line.at.y + line.aside.y };
    line.owed -= line.long;
}
```

```text
error: 'line.test.5 along and 2 down' failed:
       expected 1, found 0
error: 'line.test.in every direction it ends at the end, and it's never more than half a pixel off' failed:
```

::: quiz The line lags behind and doesn't end where it should. Why?
- [ ] `short` and `long` are swapped
- [x] It only pays when it owes more than a whole pixel, and not more than half of one
- [ ] `owed` has to start at `long`
- [ ] It should go aside first and then along

At the end it owes exactly one whole pixel, and that isn't *more* than one, so it's never paid. Compare `2 * line.owed` with `line.long`: that's "more than half", without a fraction.
:::

## Build it

### Exercise

A small drawing program in the terminal. Move a cursor with the arrow keys over a picture of 40 × 20 pixels. Enter sets a point, and the next Enter draws a line to it, in a colour you can change. Then add circles, made of short lines between points on the circle. `s` saves the picture as a PPM file, 20 times as large, so that each pixel becomes a
square of 20 × 20. Tests first: a line may go over the edge without a crash, a circle is closed, and the saved file has exactly as many bytes as it should.

```sh
zig build test --summary all
```

## Stretch

In the star, each point is joined to the one with twice its number. Try three times, four times, five times, and count the petals. Then try 2.0, 2.01, 2.02 and so on, and save a picture for each. ImageMagick turns them into a film: `magick -delay 4 star-*.ppm star.gif`.
