---
title: "A tagger"
description: "Check your understanding of word vectors, windows, training word by word, learning curves, and similarity."
group: "A neural network"
order: 9
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 30
step: 09-tagger
competency: "I can train a model and judge how good it is"
---

# A tagger

**Read first:** [A tagger](/projects/neural-network/09-a-tagger) in Projects. This lesson checks you understood it.

## Recall

::: quiz What are a word's eight numbers when training starts?
- [ ] Its letters
- [ ] Its place in the vocabulary, eight times
- [x] Small random numbers, which learning then moves
- [ ] Zeros

They are weights: rows of a matrix that learns like the others.
:::

::: quiz Which word vectors change after one example?
- [ ] All of them
- [x] Only those of the three words that were read
- [ ] Only the middle word's
- [ ] None: only the layers learn

The others had no part in the answer, so their slopes are 0.
:::

::: quiz Every answer is already right. Why does the loss keep falling?
- [ ] It is a bug
- [x] Right means the correct answer has the largest probability; the loss wants that probability to be 1
- [ ] The rate grows
- [ ] New words are added

From 0.4 to 0.99 the answer is the same and the loss is not.
:::

::: quiz Your model scores 100% on real data. What is the most likely reason?
- [ ] The network is large enough
- [x] Test data got into the training
- [ ] The rate was perfect
- [ ] Luck

Here there's a better reason: the grammar's neighbours always settle it. With real data, look for the leak.
:::

## Predict

`the` is word 1, `rider` is 8 and `can` is 20:

```zig
const s = try read("the rider can");
const w = window(s, 0);
```

::: quiz What is `w`?
- [ ] 1, 8, 20
- [x] 0, 1, 8
- [ ] 1, 1, 8
- [ ] An error

The word itself is in the middle, and before the first word is the edge, 0.
:::

## Fix it

```zig
fn window(s: corpus.Sentence, i: usize) [3]u8 {
    return .{ s.at(i - 1), s.at(i), s.at(i + 1) };
}
```

```text
src/tagger.zig:12:22: error: expected type 'isize', found 'usize'
    return .{ s.at(i - 1), s.at(i), s.at(i + 1) };
                   ~~^~~
src/tagger.zig:12:22: note: signed 64-bit int cannot represent all possible unsigned 64-bit values
```

::: quiz What would go wrong here even if the types matched?
- [ ] `i + 1` is past the end
- [x] For the first word, `i - 1` is below 0, which a usize can't hold: convert to isize first, then subtract
- [ ] Nothing
- [ ] The array is too short

In a safe build it would panic with an integer overflow. The type error arrived first.
:::

## Build it

### Exercise

A **confusion matrix**: a row for each true part of speech, a column for each guess, printed with `{f}` after 25
sentences and after 200. Which mistakes does it make early on? Tests first: each row adds up to how often that part of
speech appeared.

```sh
zig build test --summary all
```
