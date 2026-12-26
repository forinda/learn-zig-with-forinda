---
title: "Why it forgets"
description: "Check your understanding of slopes that fade or explode through time, of clipping, and of how far back a network can remember."
group: "Words"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 29-why-it-forgets
competency: "I can explain why slopes fade or explode through time, measure how far back a network remembers, and clip its slopes"
---

# Why it forgets

**Read first:** [Why it forgets](/ai/words/29-why-it-forgets) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz A memory of one number has the weight 0.5, and no tanh. How much of the slope is left after 3 steps back?
- [ ] 1.5
- [ ] 0.5
- [ ] 0.25
- [x] 0.125

0.5 · 0.5 · 0.5. After ten steps, it's less than a thousandth.
:::

::: quiz A network with 16 numbers in its memory can't recall one of four words from 100 steps ago. Why not?
- [ ] 16 numbers can't hold one of four words
- [x] While it learns, hardly any slope reaches the first word, so it never finds out that it should keep it
- [ ] It has read too few different words
- [ ] The softmax only looks at the last word

The room would be enough. What's missing is the message that this word matters.
:::

::: quiz The slopes are 6 and 8, and the limit is 5. What are they after clipping?
- [ ] 5 and 5
- [x] 3 and 4
- [ ] 6 and 5
- [ ] 1 and 3

Together they're 10 long, twice the limit. So both are halved, and the direction stays the same.
:::

::: quiz What does clipping do against slopes that fade?
- [ ] It makes them longer, up to the limit
- [ ] It keeps them at exactly 1
- [x] Nothing, they're already shorter than the limit
- [ ] It sets them to 0

It only ever shortens. For fading slopes, you need another way back.
:::

## Predict

```zig
var slope: f64 = 1;
for (0..100) |i| slope *= if (i % 2 == 0) 2 else 0.5;
std.debug.print("{d}\n", .{slope});
```

::: quiz What does it print?
- [ ] 0
- [x] 1
- [ ] 2
- [ ] A number with many digits

Twice as much and half as much cancel each other out, 50 times. What counts is the product of all factors, not whether each one is close to 1.
:::

## Fix it

```zig
pub fn clip(params: []const Grid, limit: f64) f64 {
    var most: f64 = 0;
    for (params) |param| {
        var sum: f64 = 0;
        for (param.slopes) |slope| sum += slope * slope;
        const length = @sqrt(sum);
        if (length > limit) for (param.slopes) |*slope| {
            slope.* *= limit / length;
        };
        most = @max(most, length);
    }
    return most;
}
```

```text
error: 'recall.test.clipping shortens all slopes together and keeps their direction' failed:
       expected 5, found 4
```

::: quiz The test has two grids with one slope each, 3 and −4. What's wrong?
- [ ] The square root is missing
- [ ] `limit / length` is upside down
- [x] Each grid is measured and shortened by itself, so the direction changes
- [ ] It should add up the slopes without squaring them

With a limit of 1, they'd become 1 and −1 instead of 0.6 and −0.8. First add up over all grids, then shorten all of them by the same factor.
:::

## Build it

### Exercise

Build the step: the task with the first word, the network that learns it, and clipping.

Then try an idea that sounds good. Start the memory's own weights as the **identity**: 1 on the diagonal, 0 everywhere else. At the start, the old memory then goes into the new one unchanged, apart from the tanh. Make the table for 5, 10, 20, 50 and 100 steps again, with ten networks each.

Tests first: with the identity, an empty word and a small memory, the new memory is nearly the same as the old one. Clipping 6 and 8 to 5 gives 3 and 4. And a slope that's shorter than the limit doesn't change at all. Then compare the two tables. Does it help at every distance? When I tried it, all ten networks learned it at 10 steps, but at 20 only two of ten did, fewer than before. So measure, even when an idea sounds good.

```sh
zig build test --summary all
```

## Stretch

Build an LSTM. Next to its memory, it has a second row of numbers, the cell. For each number there are three gates between 0 and 1: how much of the old cell to keep, how much of the new to add, and how much of it to show. You need the sigmoid and an operation that multiplies two grids number by number. Compare all its slopes with measured ones first.

Then let it take the same test. Start the bias of the first gate at 1, so that it keeps things at the beginning. At which distance does it begin to fail?
