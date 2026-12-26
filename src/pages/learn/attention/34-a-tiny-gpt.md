---
title: "A tiny GPT"
description: "Check your understanding of how a GPT gets from words to chances, and of the checks that tell a good loss from one that's too good."
group: "Attention"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 60
step: 34-a-tiny-gpt
competency: "I can build a small GPT from nothing but numbers, and prove with checks that it does what it should"
---

# A tiny GPT

**Read first:** [A tiny GPT](/ai/attention/34-a-tiny-gpt) in AI from scratch. This lesson checks you understood it.

## Recall

::: quiz How does a GPT write a whole sentence?
- [ ] It plans the sentence and then writes it down
- [x] It gives chances for the next word, one is drawn, and then it reads everything again with that word
- [ ] It writes all words at the same time
- [ ] It looks for a similar sentence that it has learned

It only ever makes one word. The sentence comes from doing it again and again.
:::

::: quiz A new network with 1,000 words has scores of 0. What should its first loss be?
- [ ] 0
- [ ] 1
- [x] ln 1000, about 6.9
- [ ] It depends on the text

All words are equally likely, so each one has the chance 1/1000. If you see something very different, look for the mistake before you train.
:::

::: quiz Your network's loss is far below what the grammar allows. What do you do?
- [ ] Publish it
- [ ] Train for longer
- [x] Look for the place where it can see the answer
- [ ] Make it smaller

Nobody can guess pure chance. A loss that's too good is a mistake, just like one that's too bad.
:::

::: quiz Network 1 gave "recover" 71% after known beginnings, but 19% after held-out ones. What had it learned?
- [ ] That "recover" is a rare word
- [x] Which short sentences never came during training
- [ ] The rules of the grammar
- [ ] Nothing

There are few enough of them to remember each one. The held-out sentences are the only way to notice.
:::

## Predict

```zig
const size = 32;
const depth = 2;
const words = 24;
const block = 3 * size * size + size * size + 2 * size + 8 * size * size + 4 * size;
std.debug.print("{d}\n", .{2 * words * size + depth * block + size});
```

::: quiz With vectors of 16 numbers, it's 7,120. What does it print for 32?
- [ ] 14,240
- [x] 26,528
- [ ] 28,480
- [ ] 56,960

A block grows about fourfold, but the vectors of the words and the scores only twofold. So it's a bit less than four times as many.
:::

## Fix it

```zig
for (text, next, 0..) |*word, *answer, i| {
    word.* = sentence.at(@intCast(i));
    answer.* = sentence.at(@intCast(i));
}
```

```text
error: 'gpt.test.it learns a few sentences by heart, but can't know which one comes' failed:
       try std.testing.expect(loss >= heartFloor(&list));
```

::: quiz The loss falls faster than ever before, and all slopes are right. What's wrong?
- [ ] The rate is too large
- [ ] The mask in `soft` is missing
- [x] The network reads the word that it should guess. It should be one place behind: `sentence.at(i - 1)`
- [ ] `heartFloor` is wrong

The network only learns to repeat a word. The mask can't help here, because each word may look at itself.
:::

## Build it

### Exercise

Build the step: the GPT and its checks. Do the checks in this order, and only go on when one is right.

Then find out how to stop it from learning the gaps by heart. Train four networks for each of these: vectors of 8 numbers, half as many batches, and [dropout](/ai/deeper-networks/20-dropout-and-normalising) after each half of a block. Compare the loss on the held-out sentences, and how likely "recover" is there. Does one of them help for all four seeds?

Tests first: the untrained loss is ln 24. Nobody looks ahead. All slopes agree with measured ones. And no loss is below its floor.

```sh
zig build test --summary all
```

## Stretch

Use the same grid for the words and the scores, as GPT-2 does: turned around, the vectors of the words become the final grid. That saves 384 weights. Its slopes now come from two places, so check them. And the scores can't all start at 0 any more: how large is the first loss, and how small do the vectors have to be at the start, so that it's close to ln 24? Then compare the loss and the sentences of both versions, with four seeds each.
