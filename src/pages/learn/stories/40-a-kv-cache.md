---
title: "A KV cache"
description: "Check your understanding of why earlier words' labels can be kept, of the two things a kept row has to know about its place, and of why the first timing was disappointing."
group: "Stories"
order: 6
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 40-a-kv-cache
competency: "I can keep work a program would otherwise repeat, and prove the answer did not change"
---

# A KV cache

Read [the step](/ai/stories/40-a-kv-cache) first. These questions are about what makes a kept row still true later,
and about the measurement that found the real cost somewhere other than where the work went.

## Recall

::: quiz Why is it safe to keep a word's label and value from one piece to the next?
- [ ] Because the model only looks at the last few words anyway
- [x] Because the weights are fixed while writing and a word only ever looks back, so nothing behind it can change its label
- [ ] Because labels are rounded, so small changes don't matter
- [ ] Because the store is cleared between pieces

Both halves matter. Fixed weights mean the same word gives the same label; looking only backwards means a later word
cannot reach back and alter an earlier one. In training, where the weights change every step, none of this holds.
:::

::: quiz A row kept from place 37 is read again when the story is 90 pieces long. What has to be true about how it was turned?
- [ ] It must be turned again, by 90
- [ ] It must be turned by the difference, 90 − 37
- [x] It must already be turned by 37, and stay that way: the turn marks where it was, which does not change
- [ ] It must not be turned at all while it is in the store

That is what `spinFrom` is for. A row handed to `spin` on its own would be turned by 0, as if it were the first word
in the story.
:::

::: quiz The first run with the store produced "Once upon a timeee the a thee theee". Nothing crashed. What was wrong?
- [ ] The weights were loaded from the wrong checkpoint
- [ ] The store was never filled
- [x] `soft` lets row r see r + 1 columns, so a single-row question saw only the first word of the story
- [ ] The pieces were decoded with the wrong tokenizer

The mask is what stops a word seeing the future, and it works from the row's index. With a store the question is one
row, so its index is 0 — and the whole story behind it was hidden. A wrong mask doesn't look like a bug; it looks
like a model that can't write.
:::

::: quiz The store made the model about 20 times faster, and the whole story only 1.32 times faster. What does that tell you, before looking at any code?
- [ ] That the store isn't working
- [ ] That the measurement is wrong
- [x] That most of the story's time was being spent somewhere other than the model, so speeding the model up could not give much back
- [ ] That the model is too small for a cache to help

The same reasoning as step 37's wide registers: a change can only give back as much as the thing it changes was
costing. Here the model was 29 ms of 501, and choosing the piece was 465.
:::

## Predict

::: quiz Writing 100 pieces, how many pieces does the model work out a label for — reading it all again, and from a store?
- [ ] 100 both ways; the store only saves memory
- [x] 5,050 against 100: reading it all again, the nth piece reads n pieces, and 1 + 2 + … + 100 is 5,050
- [ ] 10,000 against 100
- [ ] 5,050 against 50

The saving is the difference between a triangle and a line, which is why it compounds: at 10 pieces it is 55 against
10, and at 120 it is 7,260 against 120.
:::

## Fix it

This is meant to keep the smallest group of chances reaching `mass`, counting down from the highest:

```zig
const sorted = scratch[0..chances.len];
@memcpy(sorted, chances);
std.mem.sort(f64, sorted, {}, std.sort.asc(f64));
var cut: f64 = sorted[0];
var sum: f64 = 0;
for (sorted) |one| {
    cut = one;
    sum += one;
    if (sum >= mass) break;
}
// then: every chance >= cut is kept, the rest set to 0, and the kept ones shared out again
```

::: quiz With shares 0.644, 0.237, 0.087 and 0.032 and a mass of 0.8, what does this keep, and why?
- [ ] Two, correctly
- [x] All four: `asc` walks up from the smallest, so it adds 0.032 + 0.087 + 0.237 + 0.644 and only passes 0.8 at the last one, leaving the cut at 0.644… and then `>= cut` keeps everything above it too
- [ ] One, because the cut is too high
- [ ] Nothing, because the sum never reaches 0.8

`std.sort.desc` is what this wants. Walking up from the smallest reaches the mass only at the very end, which makes
top-p keep the whole row — the setting silently stops doing anything, and the stories get worse without any error.
:::

## Build it

### Exercise

Build the step: `cache.zig`, `spinFrom` and `softFrom`, and a `tell.fast` that writes a story from the store.

Do it in the order that catches mistakes. Write the two offset functions first, with the tests that say they are
unchanged at 0 and that a single row at place 5 matches the sixth row of a six-row grid — those two tests are what
tell you the store is sound before any story is written. Then the store, then the telling.

Then run `kept` **before** you run `speed`. A faster wrong answer is not worth having, and the same-story check is
the one that fails loudly if the turn or the mask is wrong.

```sh
zig build test --summary all
zig build run -Doptimize=ReleaseFast -- kept
zig build run -Doptimize=ReleaseFast -- speed
```

## Stretch

The store stops the story at 128 pieces, because that is how many places the model has.

Lift that limit, and say what it costs. The simplest way is a sliding store: when it is full, drop the oldest row
and carry on, so the model always sees the last 128 pieces. Write it, and then answer the question it raises — the
rows left in the store were turned by where they *were*, and if everything shifts along by one, those turns are now
wrong by one. Does it matter? Measure, don't guess: write a long story both ways, once with the turns left alone and
once with the store rebuilt from scratch each time it slides, and compare the text.

Then say which you would ship, and why. The rebuild is correct and costs a full pass; leaving the turns alone is
cheap and slightly wrong. Real models answer this question differently depending on how long their texts get, and
your measurement is the start of understanding why.
