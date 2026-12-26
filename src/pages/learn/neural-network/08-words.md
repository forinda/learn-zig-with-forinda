---
title: "Words to learn from"
description: "Check your understanding of parts of speech, a vocabulary, held-out data, conditional probability, and baselines."
group: "A neural network"
order: 8
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 20
step: 08-corpus
competency: "I can work with arrays and tables of data without a library"
---

# Words to learn from

**Read first:** [Words to learn from](/projects/neural-network/08-words) in Projects. This lesson checks you understood it.

## Recall

::: quiz Why can't a dictionary tag `climb`?
- [ ] It isn't in the vocabulary
- [x] It's a noun in one sentence and a verb in another, and only its neighbours say which
- [ ] It has five letters
- [ ] Dictionaries have no verbs

The best a dictionary can do is its most frequent use.
:::

::: quiz Why are some sentences never trained on?
- [ ] To train faster
- [x] To find out whether the model learned or remembered
- [ ] They have mistakes in them
- [ ] To save memory

A model can score 100% on its training data by remembering it.
:::

::: quiz Why is a held-out sentence chosen by its checksum, not by chance?
- [ ] Checksums are faster
- [x] The same sentence can be drawn twice, and must land on the same side both times
- [ ] Chance can't be tested
- [ ] To find damaged sentences

By chance, one copy could be trained on and another used in the test.
:::

::: quiz A colleague's tagger gets 95% on this data. What do you ask first?
- [ ] Which rate was used
- [ ] How many layers it has
- [x] What the baseline gets
- [ ] How long it trained

Counting alone gets 94.7%.
:::

## Predict

```zig
const s = corpus.draw(random, false); // say it has four words
const before = s.at(-1);
const after = s.at(4);
```

::: quiz What are `before` and `after`?
- [ ] An error: out of bounds
- [ ] null
- [x] Both 0, the edge
- [ ] `the` and `climb`

Every word needs two neighbours, so outside the sentence is the edge, on both sides.
:::

## Fix it

```zig
for (vocabulary, 0..) |known, i| if (std.mem.eql(u8, known, word)) return i;
```

```text
src/corpus.zig:25:79: error: expected type '?u8', found 'usize'
    for (vocabulary, 0..) |known, i| if (std.mem.eql(u8, known, word)) return i;
                                                                              ^
src/corpus.zig:25:79: note: unsigned 8-bit int cannot represent all possible unsigned 64-bit values
```

::: quiz A loop's index is a `usize`. What is the fix?
- [ ] Return a `usize` as text
- [x] `return @intCast(i)`: the vocabulary has fewer than 256 words, and a safe build checks it
- [ ] `@truncate(i)`
- [ ] Make `i` a u8 in the capture

`@truncate` would compile and turn word 256 into word 0 without a word.
:::

## Build it

### Exercise

Adverbs: `slowly` and `quickly`, after the verb in sentences like `the rider can climb slowly`. Work out the new
baseline on paper first, for all words and for the ambiguous ones. Tests first: the grammar allows its own sentences,
and the measured baseline is within one percent of yours.

```sh
zig build test --summary all
```
