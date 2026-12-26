---
title: "Shapes and counting"
description: "Check your understanding of growing and shrinking, blobs, and counting the things in a photo."
group: "Image processing"
order: 7
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 50
step: 44-shapes-and-counting
competency: "I can count the things in a photo, and say where they are and what my program can't do"
---

# Shapes and counting

**Read first:** [Shapes and counting](/maths/image-processing/44-shapes-and-counting) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz There are single white specks beside a large white square. What takes them away and leaves the square?
- [ ] Grow, then shrink
- [x] Shrink, then grow
- [ ] Only shrink
- [ ] Shrink twice

The specks vanish while shrinking, so they can't grow again. The square gets back what it lost.
:::

::: quiz What do you get if you grow, and then shrink?
- [ ] Always exactly the picture from before
- [ ] An empty picture
- [x] Small gaps and holes are closed
- [ ] Everything is one pixel fatter

A gap that's filled while growing has neighbours on all sides, so shrinking doesn't open it again.
:::

::: quiz Why does the program look for the blobs *inside* the outlines, and not simply for bright ones?
- [ ] It's faster
- [ ] Outlines are always closed
- [ ] Bright blobs can't be counted
- [x] Coins that touch have a line between them, and a coin in the shade has a line as well

A cut only knows bright and dark. It can't tell where one coin ends and the next begins.
:::

::: quiz The table is a blob, too. How does the program know that it isn't a coin?
- [x] It touches the edge of the photo
- [ ] It's the largest one
- [ ] It's green
- [ ] It always comes first

That's a rule for photos where all things lie well inside. A coin at the edge of the photo would be missed.
:::

## Predict

```zig
// ..#..
// .#.#.
// ..#..
var names: [15]u32 = undefined;
const found = try find(gpa, mask, &names);
std.debug.print("{d}\n", .{found.len});
```

::: quiz What does it print?
- [ ] `1`
- [ ] `2`
- [x] `4`
- [ ] `5`

The four pixels only touch at their corners, and the paint only runs left, right, up and down. So each is a blob of its own.
:::

## Fix it

```zig
for ([_]?usize{
    i -| 1,
    if (i + 1 < mask.on.len) i + 1 else null,
    if (y > 0) i - mask.width else null,
    if (y + 1 < mask.height()) i + mask.width else null,
}) |near| {
```

```text
error: 'blobs.test.the end of a row and the start of the next aren't neighbours' failed:
       expected 2, found 1
```

::: quiz It never reads outside the list. And yet there's one blob too few. Why?
- [ ] `-|` is slower than `-`
- [ ] The pixel above is missing
- [ ] Each blob is counted twice
- [x] The pixel after the last one of a row is the first of the next row, and they aren't neighbours

In the list they're side by side, but in the picture they're at opposite ends. So ask for `x`, and not for `i`.
:::

## Build it

### Exercise

How much money is on the table? Give each coin a value by its colour. Take the average colour of its pixels, turn it into a [hue and a strength](/maths/colour/25-lightness-strength-and-hue), and decide: hardly any strength is silver, and for the others, the hue tells copper from gold. Say silver is 1, copper is 0.10 and gold is 2.

Tests first: the photo of the coins gives the right sum. Then make it twice as dark, and check that it still does.

```sh
zig build test --summary all
```

## Stretch

Old photos are brown. Make one: first grey, and then mix it with colour, dark brown for black and pale yellow for white. Which function from [Half the light](/maths/colour/24-half-the-light) does nearly all of it?
