---
title: "Pictures of digits"
description: "Check your understanding of pictures as numbers, of a file format with its sizes in front, and of the simplest thing that works."
group: "Images"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 40
step: 22-pictures-of-digits
competency: "I can read a file of pictures by its description, and say what a network gets to see of them"
---

# Pictures of digits

**Read first:** [Pictures of digits](/ai/images/22-pictures-of-digits) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz A picture has 28 rows and 28 columns. At which place of the line is the pixel in row 2, column 5? Rows and columns start at 0.
- [ ] 10
- [ ] 33
- [x] 61
- [ ] 145

2 × 28 + 5. Two whole rows come before it.
:::

::: quiz The bytes of a size are 0 0 39 16. Which number is it?
- [ ] 55
- [x] 10,000
- [ ] 3,916
- [ ] 4,135

39 × 256 + 16. The largest part comes first.
:::

::: quiz Why compare with averages at all, before you build a network?
- [ ] The network needs the averages
- [x] So that you know what a network's result is worth
- [ ] It's always better than a network
- [ ] To check the files

83% sounds good, until you know that ten blurred pictures reach 82.03%.
:::

::: quiz What does a network lose when it gets the picture as a long line?
- [ ] The dark pixels
- [ ] Nothing at all, it still knows everything about them
- [x] No number is lost, but which pixels are neighbours isn't written anywhere
- [ ] The order of the rows

Places 300 and 328 are one above the other. For the network, they're just two of 784 inputs.
:::

## Predict

```zig
const averages: [2][]const f64 = .{ &.{ 0, 200 }, &.{ 100, 100 } };
const picture = [_]u8{ 60, 180 };
```

::: quiz Which average is closer, and how large are the two sums of squares?
- [x] The first one: 4,000 against 8,000
- [ ] The second one: 4,000 against 8,000
- [ ] The first one: 80 against 120
- [ ] They're equally close

60² + 20² = 4,000, and 40² + 80² = 8,000.
:::

## Fix it

```zig
size.* = std.mem.readInt(u32, file[4 + 4 * i ..][0..4], .little);
```

```text
error: 'digits.test.two small pictures' failed:
       return error.Overflow;
       all = try std.math.mul(usize, all, size.*);
```

::: quiz What's wrong?
- [ ] The file is broken
- [ ] `u32` is too small for the sizes
- [x] The largest byte comes first in this format: it has to be `.big`
- [ ] The sizes start at byte 0

Read the wrong way round, 0 0 0 2 isn't 2 but 33,554,432. Three such sizes multiplied don't even fit into a `usize`, and `std.math.mul` notices it before anything worse happens.
:::

## Build it

### Exercise

Build the step: the reader for the files, the drawing, and the averages.

Then look for something better than averages, still without a network. Don't compare a new picture with ten averages but with 5,000 pictures from the ones to learn from, and take the answer of the closest one. You know this as [nearest neighbours](/ai/learning-from-data/14-train-validate-test). Then ask the 3 or 5 closest ones.

Tests first: a picture that's among the 5,000 finds itself, with the distance 0. And if all distances are the same, you still get an answer. Then judge 500 pictures. How much better is it than 82%? And how long does it take for each picture, compared with the averages?

If you'd like more: calculate the average of all sevens, and draw the ten sevens that are furthest away from it. Do the same with the ones that are closest to the average of another digit. What do they have in common: a line through the middle, a lean, a thick pen? Would you have read all of them correctly yourself?

```sh
zig build test --summary all
```
