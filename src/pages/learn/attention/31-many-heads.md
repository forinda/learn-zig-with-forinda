---
title: "Many heads"
description: "Check your understanding of several attention heads: what they cost, why they help, and how to find out what one is good for."
group: "Attention"
order: 2
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 45
step: 31-many-heads
competency: "I can split attention into several heads without more weights, and find out what each one looks for by switching it off"
---

# Many heads

**Read first:** [Many heads](/ai/attention/31-many-heads) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz A word is 32 numbers, and there are 4 heads. How long is a question of one head?
- [ ] 4 numbers
- [x] 8 numbers
- [ ] 32 numbers
- [ ] 128 numbers

32 divided by 4. Side by side, the results of all heads are 32 numbers again.
:::

::: quiz What can two heads do that one can't?
- [ ] See words that come later
- [ ] Use fewer weights
- [x] Look at two different words with a large share each, and keep what they found apart
- [ ] Give out shares that add up to more than 1 in one head

In one head, two words have to divide the 100% between them, and what they hand over is added up.
:::

::: quiz What is the grid at the end for, the one that mixes?
- [ ] It makes the shares add up to 1
- [x] It lets everything that the heads found reach all numbers of the word
- [ ] It hides later words
- [ ] It decides which head is best

Without it, the first head could only ever change the first few numbers, and the second one only the next few.
:::

::: quiz A head looks at the first word 96% of the time. What do you know about it?
- [ ] The first word is the most important one
- [ ] The network can't work without this head
- [ ] The head is broken
- [x] Where it looks, but not yet whether that matters

Switch it off and measure. Some heads hardly change anything.
:::

## Predict

```zig
const count = 8;
const size = 16;
// 3 grids for each head, and one that mixes.
const weights = count * 3 * size * (size / count) + size * size;
```

::: quiz What is `weights`, and what would it be with `count = 1`?
- [ ] 6,400, and 1,024
- [x] 1,024 both times
- [ ] 1,024, and 128
- [ ] 304, and 1,024

`count` cancels out: 3 · 16 · 16 + 16 · 16.
:::

## Fix it

```zig
for (shares, 0..) |*share, i| {
    const seen = try Head.look(graph, own[0..3], words);
    share.* = seen.shares;
    all = if (i == 0) seen.found else try graph.join(all, seen.found);
}
```

```text
error: 'heads.test.each head asks a question of its own' failed:
       /home/forinda/sdk/zig/lib/std/testing.zig:584:14: 0x1253979 in expect (std.zig)
           if (!ok) return error.TestUnexpectedResult;
```

::: quiz All other tests pass, even the one that measures all slopes. What's wrong?
- [ ] `join` has its two grids the wrong way around
- [ ] The first head should be skipped
- [x] Every head uses the first three grids. It should be `own[3 * i ..][0..3]`
- [ ] The heads need to see different words

It's a network that works, only not the one you wanted: the same head several times. Its slopes are right, and the unused grids have the slope 0, which is right as well. That's why it needs a test of its own.
:::

## Build it

### Exercise

Build the step: `join`, the heads, and the training on sentences.

Then switch heads off in Zig. Give `Guesser` a way to replace what one head found with zeros. Measure the loss on 1,000 sentences without each of the four heads, one after another. Which one costs the most?

Tests first: with all heads on, nothing changes. With all heads off, the network only knows the last word, so changing any earlier word makes no difference. Then train a second network with another seed. Do its heads have the same jobs, in the same order?

If you'd like more: all heads do the same work, only with other weights. So do it all at once: one large grid each for questions, labels and values, and the shares of all heads in a single operation of the graph. Compare the results and all slopes with those of `look`. Then measure how much faster it is, with 4 and with 16 heads, and texts of 30 and 300 words.

```sh
zig build test --summary all
```
