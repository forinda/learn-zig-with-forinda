---
title: "A writer"
description: "Check your understanding of language models, picking by chance, context, perplexity, and the best loss possible."
group: "A neural network"
order: 10
layout: /src/layouts/lesson-layout.tscl
steps: true
minutes: 35
step: 10-writer
competency: "I can train a model and judge how good it is"
---

# A writer

**Read first:** [A writer](/projects/neural-network/10-a-writer) in Projects. This lesson checks you understood it.

## Recall

::: quiz Who labels the examples a language model learns from?
- [ ] People, word by word
- [ ] The tagger
- [x] Nobody: the right answer is the word that comes next in the text
- [ ] The baseline

That's why they can learn from so much text.
:::

::: quiz Why pick the next word by chance, and not always the most likely one?
- [ ] It is faster
- [x] Always taking the most likely writes the same sentence every time
- [ ] The most likely is often wrong
- [ ] Zig has no argmax

After `the`, many words are equally right.
:::

::: quiz Why can't the writer's loss reach 0?
- [ ] It has too few weights
- [x] The next word really is chance: even knowing the grammar perfectly leaves 1.414
- [ ] f32 rounds it up
- [ ] It was trained too briefly

That floor is the entropy of the sentences.
:::

::: quiz A model has a loss of 1.458. What is its perplexity, and what does it mean?
- [ ] 1.458 words were wrong
- [x] About 4.3: as unsure as choosing among 4.3 equally likely words
- [ ] 145.8%
- [ ] 24: the size of the vocabulary

Perplexity is e^loss, which undoes the ln(n) of a guess among n.
:::

## Predict

```zig
const chances = [_]f32{ 0.5, 0.25, 0.25 };
const next = pick(&chances, 0.6);
```

::: quiz What is `next`?
- [ ] 0
- [x] 1
- [ ] 2
- [ ] 0.25

0.6 - 0.5 leaves 0.1, still above 0. Taking away 0.25 goes below, at place 1.
:::

## Fix it

```zig
const next = pick(w.model.forward(w.before(s, s.len, &buffer)), random.float(f64));
```

```text
src/writer.zig:65:89: error: expected type 'f32', found 'f64'
            const next = pick(w.model.forward(w.before(s, s.len, &buffer)), random.float(f64));
                                                                            ~~~~~~~~~~~~^~~~~
src/writer.zig:77:35: note: parameter type declared here
```

::: quiz Why does Zig refuse an f64 here?
- [ ] f64 is slower
- [ ] `pick` only takes whole numbers
- [x] Turning an f64 into an f32 can lose digits, so it has to be asked for: use `random.float(f32)`
- [ ] The seed is wrong

The other way, f32 to f64, loses nothing and happens by itself.
:::

## Build it

### Exercise

Saving: `neuro train` writes the writer's weights to `neuro.bin`, and `neuro write` reads them and doesn't train. Give the
file a magic number, a version and the shapes, as in [binary files](/guide/file-io/45-binary-files). Tests first: a
writer saved and loaded gives the same probabilities, and a file with the wrong shapes is refused.

```sh
zig build test --summary all
```

## Stretch

Your own language. Replace the grammar's words and patterns with Swahili, or any language you speak, where the parts of
speech come in another order (`mpanda baiskeli mchovu`, the adjective after its noun). Predict three things on paper
before you train: the baseline, the floor, and how many words back the writer needs. Then measure all three.
