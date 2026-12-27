---
title: "Choosing words well"
description: "Check your understanding of why picking in proportion to the shares goes wrong, of what heat, top-k and top-p each do, and of the one thing none of them changes."
group: "Stories"
order: 5
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 39-choosing-words-well
competency: "I can choose how a model picks its next word, and say what each setting costs"
---

# Choosing words well

Read [the step](/ai/stories/39-choosing-words-well) first. These questions are about why a trained model wrote
nonsense, and about three ways of fixing it that leave every weight exactly where it was.

## Recall

::: quiz The model's top 14 pieces hold 0.8848 of the chance. Why is handing the other 0.1152 to 2,034 pieces a problem, when each one is tiny?
- [ ] Because small numbers are inaccurate in floating point
- [x] Because they are tiny individually but large together: about one pick in ten lands there, and one wrong piece sends everything after it astray
- [ ] Because the model should give them all exactly zero
- [ ] Because the tokenizer made too many pieces

Measured over 40 places, the 2,008 pieces outside the top 40 held 0.098 between them. In a sixty-piece story that is
roughly six picks from the part of the field the model is least sure about, and the next piece is always chosen from
a sentence that already went wrong.
:::

::: quiz At heat 1.5 and 2.0 the output contained *timeboel*, *rady* and *silforting*. Why does raising the heat produce things that are not words at all?
- [ ] The model forgets its training at high heat
- [ ] The random numbers stop being uniform
- [x] The model picks pieces, not words. Flattening the shares lets it choose pieces that don't join into anything
- [ ] High heat overflows the exponential

This is the tokenizer from step 35 becoming visible. At heat 1 the model's own confidence keeps the pieces joining
up; flatten it enough and the joins go first, before the grammar does.
:::

::: quiz Top-k with k = 40 kept 40 pieces at every place. Where in the measured story was that badly wrong, in both directions?
- [ ] Nowhere: 40 is a good default
- [x] At place 7 the top piece held 0.948, so 40 was 39 too many; at place 8 it held 0.202 and 185 pieces were needed to reach 0.9
- [ ] Only where the model was sure
- [ ] Only at the very first piece

k is a fixed count in a field that is not a fixed size. That is the whole case for counting by share instead.
:::

::: quiz What does top-p change about the model's opinion?
- [ ] It sharpens it, like a low heat
- [ ] It flattens it, like a high heat
- [x] Nothing. It keeps the smallest group reaching p and rescales those, leaving their proportions to each other intact
- [ ] It retrains the last layer

None of the three touches a weight. Heat changes the proportions; top-k and top-p only decide who is still in the
roll, then share out what the cut pieces were holding.
:::

## Predict

::: quiz A row has shares 0.644, 0.237, 0.087 and 0.032. With `top-p` at 0.8, how many pieces are kept, and what is the first one's share afterwards?
- [ ] 1 piece, share 1.0
- [x] 2 pieces: 0.644 alone is under 0.8, and 0.644 + 0.237 = 0.881 reaches it. Afterwards the first holds 0.644 / 0.881 = 0.731
- [ ] 3 pieces, because 0.8 falls inside the third
- [ ] 2 pieces, and the first still holds 0.644

The group is the *smallest* that reaches p, so the piece that takes the total over the line is kept. Then the kept
shares are divided by what they add to, which is why the first grows from 0.644 to 0.731.
:::

## Fix it

This `keepTop` is meant to keep the `k` highest chances and zero the rest. It has a bug that only shows when two
pieces have the same chance:

```zig
fn keepTop(chances: []f64, k: usize) void {
    if (k == 0 or k >= chances.len) return;
    const cut = nth(chances, k - 1);
    var kept: f64 = 0;
    for (chances) |*chance| {
        if (chance.* >= cut) {
            kept += chance.*;
        } else chance.* = 0;
    }
    for (chances) |*chance| chance.* /= kept;
}
```

::: quiz With `k = 2` and chances `{ 0.4, 0.3, 0.3 }`, what does this keep, and why is that wrong?
- [ ] It keeps 2, correctly
- [x] It keeps all 3: the cut is 0.3, and `>= cut` is true for both of the tied pieces as well as the first
- [ ] It keeps 1, because the cut is too high
- [ ] It divides by zero

`>= cut` can hold for more than k pieces when several are equal. The step's version counts as it goes — `if
(chance.* >= cut and taken < k)` — so exactly k survive however many are tied.
:::

## Build it

### Exercise

Build the step: `choose.zig` with the three ways and the `nth` that finds the kth largest without sorting, and
`tell.zig` that writes a story a piece at a time with any of them.

You need a trained model: use the checkpoint from the training run of the step before this one, or train your own
for as long as you can spare. Then run the four modes and look at what comes out — `write` for the four side by
side, `heat` for the knob, `field` for how many pieces each place offers, and `steady` for the check.

Tests first, and they do not need the model: ten of them pin the behaviour on rows you write by hand. Heat of 1 must
equal plain picking to twelve decimal places; heat near 0 must always give the highest score whatever the roll;
top-k must keep exactly k; top-p must keep more where the row is flat than where it is peaked; and every way must
still add to 1.

```sh
zig build test --summary all
zig build run -Doptimize=ReleaseFast -- steady
```

### Going further

The step measured one number that decides everything: the tail held 0.098, so about one pick in ten was coming from
pieces ranked below the top 40. That was measured on a model two-fifths of the way through its training.

Measure it again as the model learns. Take checkpoints from several points in the run — early, middle, late — and
for each one walk a fixed story and work out what the tail holds and how many pieces top-p 0.9 keeps on average.
Then say what happens to both numbers as the loss falls, and why.

Before you run it, write down what you expect. A model that has learned more should be more certain, so the tail
should shrink and top-p should keep fewer pieces — which would mean the settings that matter most are the ones a
*weak* model needs. If your numbers say otherwise, that is the more interesting answer, and the one worth explaining.
