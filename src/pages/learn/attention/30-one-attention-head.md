---
title: "One attention head"
description: "Check your understanding of questions, labels and values, of shares, and of the mask that keeps a word from looking ahead."
group: "Attention"
order: 1
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 50
step: 30-one-attention-head
competency: "I can build an attention head, explain its questions, labels and values, and keep every word from looking ahead"
---

# One attention head

**Read first:** [One attention head](/ai/attention/30-one-attention-head) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz What decides how much a word takes from another one?
- [ ] How far away it is
- [x] How well its question fits the other word's label
- [ ] How large the other word's value is
- [ ] How often the other word comes up

The value only says what is handed over. How much of it is decided by question and label.
:::

::: quiz A question fits all four words it sees equally well. What share does each of them get?
- [ ] 0%
- [x] 25%
- [ ] 100%
- [ ] It depends on how well they fit

Equal scores give equal shares, whether they're all 0 or all 50. Only the differences count.
:::

::: quiz In a text of 10 words, how many shares aren't forced to be 0 by the mask?
- [ ] 10
- [ ] 45
- [x] 55
- [ ] 100

The first word sees 1, itself. The second one sees 2, and so on up to 10. 1 + 2 + … + 10 = 55.
:::

::: quiz Why does attention learn to recall a word from 100 steps back, when a small memory didn't?
- [ ] It has more weights for each distance
- [ ] It reads the text several times
- [x] The slope gets to each word in one step, rather than being multiplied 100 times
- [ ] The softmax makes slopes larger

It's shared among the words, so a bit less arrives when there are more of them. But it doesn't fade away.
:::

## Predict

```zig
// The three words hand over 1, 0 and 0. Their scores:
const scores = [_]f64{ 100, 0, 0 };
```

::: quiz What does the head find, roughly, and what if all three scores are divided by 1,000 first?
- [ ] 100, and then 0.1
- [x] 1, and then about a third
- [ ] 1, and then 1
- [ ] A third both times

With a difference of 100, the first word takes practically everything. With 0.1, 0 and 0, all three get nearly the same: 35.6%, 32.2%, 32.2%.
:::

## Fix it

```zig
for (0..x.rows) |r| {
    const seen = x.values[r * x.cols ..][0..x.cols];
    const most = std.mem.max(f64, seen);
    // ... softmax of `seen`
}
```

```text
error: 'attention.test.a later word changes nothing for the earlier ones' failed:
       slices differ. first difference occurs at index 0 (0x0)
```

::: quiz In training, this network has a wonderful loss. But it writes nonsense. What's wrong?
- [ ] `most` should be the smallest score
- [x] Row `r` may only use the first `r + 1` scores: `[0..@min(r + 1, x.cols)]`
- [ ] The rows and columns are the wrong way around
- [ ] The shares don't add up to 1

Each word sees the whole text, so it can copy the next word instead of guessing it. When it writes, there is no next word yet.
:::

## Build it

### Exercise

Build the step: the two new operations, the head, and the network that recalls.

Then give the test a twist. Now there are **two** colours in each text, at random places, and the question comes in two kinds: "the first one?" and "the last one?". Train a network for that. How many texts does it get right?

Tests first: a later word changes nothing for the earlier ones. All shares of a row add up to 1. And if you swap two words before the last one, what does the last one find? Look closely at the result of that test. It tells you why the network can't do this exercise yet, and what's missing.

If you'd like more: attention needs many scores, but not all of them at the same time. When a network writes, it adds one word after another. The questions of the old words have already been answered. Write a head that keeps the labels and values of all words it has seen, and calculates only one new row for each new word. Check that it finds exactly the same as `look`, and count the multiplications of both for a text of 100 words.

```sh
zig build test --summary all
```
