---
title: "Terminal colours"
description: "Check your understanding of sixteen, 256 and millions of colours, and of when to use none."
group: "Terminal"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 47-terminal-colours
competency: "I can use colours in every terminal, and my program is just as clear without them"
---

# Terminal colours

**Read first:** [Terminal colours](/maths/terminal/47-terminal-colours) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz For the word "error", why is one of the sixteen named colours a good choice?
- [x] The reader's terminal decides what "red" looks like, and has chosen one that's easy to read there
- [ ] It's always exactly the same red
- [ ] The others can't be used for text
- [ ] It works in files as well

People choose a theme that suits their eyes. Named colours respect that.
:::

::: quiz Why are there 24 greys besides the cube?
- [ ] Greys are the most popular colours
- [ ] To make 256 with the sixteen
- [x] The cube only has six steps, and between black and the next one there's a large gap
- [ ] The cube has no greys at all

It does have six: black, white and four between. That's too few for soft shades.
:::

::: quiz The output goes to a file. How many colours should your program use?
- [ ] 256, that's the middle
- [ ] As many as `COLORTERM` says
- [ ] Sixteen
- [x] None

In a file, the orders for the terminal are just junk between the words.
:::

::: quiz What's wrong with a green dot for "passed" and a red dot for "failed"?
- [ ] Dots are too small
- [x] Someone who can't tell the two colours apart, or sees none, can't tell the two results apart
- [ ] Red and green aren't among the sixteen
- [ ] Nothing

Say it with a word or a sign as well. Then the colour is a help, and not a condition.
:::

## Predict

```zig
const color: Color = .{ .r = 95, .g = 255, .b = 135 };
std.debug.print("{d}\n", .{palette.nearest(color, .many)});
```

::: quiz What does it print?
- [ ] `99`
- [x] `84`
- [ ] `68`
- [ ] `122`

The steps are 0, 95, 135, 175, 215 and 255. So red is step 1, green step 5 and blue step 2: 16 + 36 + 30 + 2 = 84.
:::

## Fix it

```zig
.many => few.nearest(all[16..], color),
```

```text
error: 'palette.test.the nearest one' failed:
       expected 208, found 192
```

::: quiz The nearest colour is right, but its number is wrong. Why?
- [ ] `nearest` counts from 1
- [x] It counts from the start of the part it was given, and that begins at 16
- [ ] The greys come first
- [ ] 208 isn't in the cube

`all[16..]` begins with number 16, but for `nearest` that's number 0. So add 16 again.
:::

## Build it

### Exercise

Bring colours to the letters from [ASCII art](/maths/terminal/45-ascii-art). Each letter gets the colour of its piece of the photo, at full strength, because the ink already takes care of the light. Use `change`, so that it works in every terminal, and only send an order if the colour is another one than before.

Tests first: with `.none`, the text is exactly the same as without colours. With `.full`, a picture in one colour has a single order per line at most. And if you take away all orders, the same letters are left.

```sh
zig build test --summary all
```

## Stretch

The ring has 180 × 60 points, however large it is. With 200 columns, it gets holes. How many points does it need, so that no letter is left out? And can you find it out without trying?
