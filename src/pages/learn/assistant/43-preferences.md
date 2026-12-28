---
title: "Preferences"
description: "Check your understanding of the DPO loss and its log 2 starting point, and of how a model can score better on exactly what you trained it for while getting worse at everything."
group: "Assistant"
order: 3
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 43-preferences
competency: "I can train on preferences, and notice when a rising score is being paid for somewhere else"
---

# Preferences

Read [the step](/ai/assistant/43-preferences) first. These questions are about the loss, the check that it starts
where it should, and the reason a measurement can improve while the thing it measures gets worse.

## Recall

::: quiz At step 0 of every run the loss reads 0.6931. Why, and why is that worth checking?
- [x] Because the model being trained is still identical to the frozen copy, so `z` is 0 and `-log σ(0)` is log 2 — a different number at step 0 would mean the two models differ when they cannot
- [ ] Because the loss is initialised to log 2 and only changes later
- [ ] Because beta is 0.1 and 0.1 × log 20 is about 0.69
- [ ] Because half the pairs are right and half are wrong at the start

It is the same kind of check as LoRA's `B = 0`: a value the arithmetic fixes exactly, so any drift means something
is wired wrong rather than merely training badly.
:::

::: quiz Why is the worse answer of a pair a well-written story rather than nonsense?
- [ ] Because nonsense would make the loss overflow
- [x] Because it should be worse in exactly one way — it isn't what was asked for — so what the model learns to prefer is obeying the instruction and not merely fluent text
- [ ] Because TinyStories contains no nonsense
- [ ] Because both answers must be the same length

If the worse answer were broken text, a model could score the pair correctly by preferring fluency, which it
already does, and nothing about instructions would be learned.
:::

::: quiz Preference training is run on step 41's fine-tuned model rather than the base model. Why?
- [x] Because a preference refines a model that already answers instructions — it is not a cheaper way to teach it to answer them at all
- [ ] Because the base model's weights are frozen
- [ ] Because the base model has no optimiser state
- [ ] Because the pairs were built from the fine-tuned model's output

The frozen reference is that same fine-tuned model, so `beta` measures the distance from where the run started,
not from the base.
:::

::: quiz The gentlest rate took the preference from 46% to 49%. At 1e-3 — ten times harder — what happened to it?
- [ ] It rose much further, to about 64%
- [ ] It stayed near 49%, and only the writing suffered
- [x] It fell to 32.5%, below where it started, while the loss on plain stories went from 2.59 to 13.42 and the model wrote the asked-for thing in 0 of 900 tries
- [ ] It preferred the worse answer on the training pairs, but not on held-back ones

Pushing harder on the proxy did not buy more of the proxy. The run paid for nothing, which is a worse deal than
paying for something, and only the second number makes that visible.
:::

## Predict

::: quiz A model assigns almost no probability to every text, but slightly less to the worse answer than the better one. How does it score on "prefers the better answer", and what does that tell you about the measurement?
- [ ] Badly, because its probabilities are too low
- [x] Perfectly — the measurement is a comparison between two given answers, so it never asks the model to produce anything, which is how a gauge can rise while the model becomes useless
- [ ] It cannot be scored, since the probabilities underflow
- [ ] It scores 50%, because both answers are equally unlikely

That is a proxy, and optimising a proxy hard gets you a model that is excellent at the proxy. The guard is to
measure something the proxy cannot fake — here, the loss on ordinary text.
:::

## Fix it

This works out one answer's total loss under the model:

```zig
pub fn total(graph: *Graph, scores: Id, answers: []const usize, from: usize) !Id {
    return graph.costFrom(scores, answers, from);
}
```

::: quiz `costFrom` averages over the rows it scores. What goes wrong if `total` returns that average?
- [ ] Nothing: an average and a total differ by a constant, which cancels in `z`
- [x] The two answers are scored over different numbers of rows only if their lengths differ — but the real problem is that `z` is then a difference of per-word averages, so a long answer and a short one are compared on the wrong scale, and beta no longer means what it says
- [ ] It makes the loss negative
- [ ] It crashes when `from` is 0

A preference is between whole answers. The fix is one multiplication by the number of rows scored, and the symptom
without it is not a crash but a loss that is quietly measuring something else.
:::

## Build it

### Exercise

Build the step: the pairs, `softly`, the DPO loss, and the two measurements.

Write `softly` carefully: `log(1 + e^x)` overflows for a large `x`, and the honest version returns `x` there. Test
it at 0, at 2, and at 800.

Then write the `log 2` test before you train anything, and measure the loss on plain stories from the first run,
not after something looks wrong. The step's whole finding depends on having that second number, and it costs one
line.

```sh
zig build test --summary all
zig build run -Doptimize=ReleaseFast -- choosing
zig build run -Doptimize=ReleaseFast -- teach 400 1e-4 0.1
zig build run -Doptimize=ReleaseFast -- obey
```

### Going further

The step found no setting where the preference rose and the writing held still, over eight runs, and none where
pushing harder bought more preference. That is a search, not a proof.

Three things worth trying, each a different guess about why:

- **Fewer pairs, more passes.** Every run here saw each pair under once. Does a smaller set, seen repeatedly,
  separate the two curves?
- **Adapters instead of the whole model.** Step 42 trained 66,816 numbers rather than 509,888. A change that small
  may not have room to wreck the writing — or may simply learn less.
- **A bigger model.** The step's claim is that 509,888 weights have no slack to spend. The way to test it is a
  model with more of them, and the honest version of that experiment says in advance what result would change
  your mind.

Pick one, predict the shape of both curves before you run it, and say afterwards whether the trade moved or only
slid along.
