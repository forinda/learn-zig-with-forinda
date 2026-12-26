---
title: "Panels and keys"
description: "Check your understanding of splitting a window without gaps, the focus, and windows that change."
group: "Terminal"
order: 6
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 50
step: 50-panels-and-keys
competency: "I can split a terminal window into panels that fit at every size, and steer them with the keys"
---

# Panels and keys

**Read first:** [Panels and keys](/maths/terminal/50-panels-and-keys) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz Why does the program round the borders and not the sizes?
- [ ] It's faster
- [x] Then each part begins exactly where the one before ends, and the last one ends at the edge
- [ ] Then all parts are equally large
- [ ] Sizes can't be rounded

Rounding each size by itself makes a small mistake each time, and they add up to a gap.
:::

::: quiz How do you see which panel has the focus, in a terminal without colours?
- [ ] You don't
- [ ] It's the largest one
- [ ] It blinks
- [x] Its border is thick

It's the rule from Terminal colours: never colour alone.
:::

::: quiz The window has a new size. Why does the program send all cells again?
- [x] Nobody knows what the terminal shows now
- [ ] The colours have changed
- [ ] The keys would be lost otherwise
- [ ] It does that in each frame

Some terminals move the text to other lines, others cut it off. So clear it, and start from nothing.
:::

::: quiz The focus is on a panel, and in a smaller window there's no room for it. What should happen?
- [ ] The app ends
- [ ] Nothing, it comes back later
- [x] The focus goes to a panel that you can see
- [ ] The panel is drawn over another one

Otherwise the next key would change something invisible.
:::

## Predict

```zig
const parts = (Area{ .width = 10, .height = 1 }).split(.across, 3, .{ 1, 1, 1 });
std.debug.print("{d} {d} {d}\n", .{ parts[0].width, parts[1].width, parts[2].width });
```

::: quiz What does it print?
- [ ] `3 3 3`
- [ ] `4 3 3`
- [x] `3 3 4`
- [ ] `3 4 3`

The borders are 0, 10/3 = 3, 20/3 = 6 and 10. So the parts are 3, 3 and 4 wide.
:::

## Fix it

```zig
const long = std.unicode.utf8ByteSequenceLength(text[i]) catch 1;
const end = i + long;
const c = std.unicode.utf8Decode(text[i..end]) catch '?';
```

```text
error: 'screen.test.a text that was cut off in the middle of a character' terminated with signal ABRT with stderr:
panic: index out of bounds: index 4, len 3
```

::: quiz With most texts it works. With a text that was cut off somewhere, it crashes. Why?
- [ ] `?` isn't a letter
- [x] The first byte promises more bytes than there are, so `end` is past the end of the text
- [ ] `i` is never increased
- [ ] The text is too wide for the window

`é` has two bytes. If a text is cut off between them, only the first is left. So ask first if the whole character is there, and if not, write `?`.
:::

## Build it

### Exercise

A panel with a list that's longer than the panel: say, the names of all files in a folder. The arrows move the chosen line, and the list scrolls so that it's always in view. In the border below, show where you are, as in `12 of 240`.

Tests first: with 100 names and 10 lines, number 0 shows 0 to 9, and going down to number 10 shows 1 to 10. When the panel gets smaller, the chosen line is still in view. An empty folder doesn't crash.

```sh
zig build test --summary all
```

## Stretch

The ring has 180 × 60 points, however large it is. With 200 columns, it gets holes. How many points does it need, so that no letter is left out? And can you find it out without trying?
