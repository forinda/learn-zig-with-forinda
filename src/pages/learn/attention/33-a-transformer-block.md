---
title: "A transformer block"
description: "Check your understanding of the two halves of a block, of the way past them, and of why some tasks need two blocks."
group: "Attention"
order: 4
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 55
step: 33-a-transformer-block
competency: "I can build a transformer block, stack it, and show by measuring what each of its parts is good for"
---

# A transformer block

**Read first:** [A transformer block](/ai/attention/33-a-transformer-block) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz In which half of a block do words learn something from other words?
- [x] Only when they look back
- [ ] Only when they think
- [ ] In both
- [ ] In neither, that only happens between blocks

The small network works on each word on its own. It only gets what the heads have already brought.
:::

::: quiz Why can't one block go on with a pattern of any length?
- [ ] It has too few weights
- [ ] Its heads can't look far enough back
- [x] To find the right letter, each one must already know who stood before it, and that takes a step of its own
- [ ] The mask hides the letter it would need

The first block notes for each letter who came before it. Only then can the second one search for that.
:::

::: quiz A block has learned nothing useful, and both of its halves add 0. What does the next block get?
- [ ] Only zeros
- [ ] The levelled words
- [x] The words just as they were
- [ ] Random numbers

That's the way past. A block that isn't needed does no harm.
:::

::: quiz In my small network, levelling made no difference. What follows from that?
- [ ] Levelling is useless
- [ ] The measurement must be wrong
- [ ] Every network should leave it out
- [x] With two blocks you don't need it, and with 24 the numbers grow without it

An experiment answers the question that you asked. For another depth, you have to ask again.
:::

## Predict

```zig
// Without levelling, a block adds half of its input to it.
var long: f64 = 1;
for (0..24) |_| long += 0.5 * long;
std.debug.print("{d:.0}\n", .{long});
```

::: quiz What does it print, roughly?
- [ ] 13
- [ ] 24
- [x] 17,000
- [ ] 17 million

1.5 to the power of 24 is 16,834. If each block always added 0.5, no matter how large its input is, it would be 13.
:::

## Fix it

```zig
const before = try block.levelled(graph, words, rest[1]);
// ... the heads look at `before`, and `all` is what they found
const looked = try block.added(graph, before, try graph.dot(all, rest[0]));
```

```text
error: 'block.test.a block that finds nothing passes its words on unchanged' failed:
       slices differ. first difference occurs at index 0 (0x0)
```

::: quiz It learns, but worse than it should, and all slopes are right. What's wrong?
- [ ] The heads should look at `words`
- [ ] `all` has to be levelled too
- [x] What was found has to be added to `words`, not to `before`
- [ ] `rest[0]` is the wrong grid

Then the way past isn't free any more: each block changes the word by levelling it. How large it was gets lost.
:::

## Build it

### Exercise

Build the step: the block with its two halves, the stack, and the two tasks.

Then look for the trick yourself. Train two blocks with **one** head each on patterns. Print the shares of both blocks for a pattern of five letters. Does the first one still look one letter back? And if you train it five times with different seeds, does it always find the same trick?

Tests first: a block that finds nothing passes its words on unchanged. After levelling, each word has the mean 0 and the deviation 1. And in the sums, 3, 7, 2 is followed by 4.

If you'd like more: put the levelling behind each half instead of in front of it, after what was found has been added. That's how the first transformer did it, in 2017. Compare both ways with 2, 6 and 12 blocks on the pattern task, with the same number of batches. Then find out what happens to the slopes at the first block. Why did nearly everybody move the levelling to the front?

```sh
zig build test --summary all
```
