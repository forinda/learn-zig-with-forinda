---
title: "Brightness and contrast"
description: "Check your understanding of histograms, stretching, tables of answers, and the best cut between dark and bright."
group: "Image processing"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 39-brightness-and-contrast
competency: "I can read a photo from its histogram, give it more contrast, and find the best cut between dark and bright"
---

# Brightness and contrast

**Read first:** [Brightness and contrast](/maths/image-processing/39-brightness-and-contrast) in Maths for graphics. This lesson checks you understood it.

## Recall

::: quiz All bars of the histogram are in one narrow heap in the middle. What does the photo look like?
- [ ] Too dark
- [ ] Too bright
- [ ] Half of it is black, and half is white
- [x] Dull: nothing is really dark or really bright

The numbers lie close together, so there's hardly any difference to see. That's a lack of contrast.
:::

::: quiz You flip a photo. What happens to its histogram?
- [x] Nothing, because it only counts, and doesn't know where the pixels are
- [ ] It's flipped as well
- [ ] It gets twice as high
- [ ] It can't be known without counting again

Two quite different photos can have the same histogram.
:::

::: quiz Why does stretching leave out a few pixels at both ends?
- [ ] They're outside of the picture
- [ ] To save time
- [x] Otherwise a single white speck would be enough, and nothing gets stretched
- [ ] Black and white can't be stretched

The speck already has 255. So from the darkest to the brightest there'd be no room left to win.
:::

::: quiz Why first work out a table with 256 answers?
- [ ] The numbers are more exact that way
- [x] There are only 256 different questions, but millions of pixels that ask them
- [ ] So that the photo can be changed back
- [ ] Because each colour needs a table of its own

Looking something up is much faster than working it out, and the code gets simpler too.
:::

## Predict

```zig
const change = stretch(count(&.{ 50, 60, 100 }));
std.debug.print("{d} {d}", .{ change[60], change[30] });
```

::: quiz What does it print?
- [ ] `60 30`
- [x] `51 0`
- [ ] `10 -20`
- [ ] `153 0`

60 is a fifth of the way from 50 to 100, and a fifth of 255 is 51. And 30 is darker than the darkest, so it's held at 0.
:::

## Fix it

```zig
for (&change, 0..) |*to, n| {
    to.* = @intCast((std.math.clamp(n, low, high) - low) * 255 / (high - low));
}
```

::: quiz This works for every photo of the coins. Then somebody takes a photo with the cap on the lens, and the program crashes. Why?
- [ ] Black can't be stretched to 0
- [ ] The photo has no pixels
- [x] There's only one number in it, so `high - low` is 0, and dividing by 0 crashes
- [ ] `clamp` needs different types

A picture in a single colour has no contrast that could be stretched. So it should stay as it is, and that needs an `if`.
:::

## Build it

### Exercise

The best cut loses the copper coin in the shade, because one number has to do for the whole photo. So use many: for each pixel, a cut of its own. Take the middle of all numbers in a square around it, 15 pixels to each side, and cut a little above that.

Tests first: a picture in a single colour stays all black, a bright dot on a dark picture gets white, and so does the same dot if the whole picture gets 50 darker. How many coins do you see now?

```sh
zig build test --summary all
```

## Stretch

Old photos are brown. Make one: first grey, and then mix it with colour, dark brown for black and pale yellow for white. Which function from [Half the light](/maths/colour/24-half-the-light) does nearly all of it?
