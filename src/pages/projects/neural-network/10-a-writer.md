---
title: "A writer"
description: "A language model: predict the next word, pick it by chance, and repeat. Context, perplexity, and the best loss possible worked out from the grammar, so you know how good the writer is."
group: "A neural network"
order: 10
step: 10-writer
---

# A writer

The same network, with one change to the question. The tagger read three words and chose a part of speech. The writer
reads the last few words and chooses **the next word**. Do that again and again, and it writes.

That's a **language model**. The ones behind today's assistants answer the same question, with a far larger network
and a far better way of looking back.

## Sentences without labels

Every sentence is several examples, and nobody has to label them: the right answer is the word that came next.

```text
.  .  .  .  .      →  the
.  .  .  .  the    →  rider
.  .  .  the rider →  can
.  the rider can   →  recover
the rider can recover →  .            the edge: the sentence is over
```

(`.` is the edge, word 0.) This is why language models can learn from so much text: it needs no one to go through it by
hand.

<<< @/code/projects/neuro/steps/10-writer/src/writer.zig#writer

`Model` hasn't changed at all. It reads `context` words and chooses among 24 answers instead of 7.

<<< @/code/projects/neuro/steps/10-writer/src/writer.zig#train

One refinement: the rate shrinks as training goes on. Large steps get close quickly. But for a writer the slopes never
become 0, because the next word is never certain, so large steps would keep it jumping around the bottom of the valley. Small ones
let it settle.

## Picking a word

After `the`, the network gives several nouns and adjectives a chance each. If it always took the most likely, it would write
the same sentence every time. So pick by chance, each word as often as its probability says. Lay the probabilities end
to end along a line from 0 to 1, throw a dart, and see where it lands:

<<< @/code/projects/neuro/steps/10-writer/src/writer.zig#pick

<<< @/code/projects/neuro/steps/10-writer/src/writer.zig#write

```text
$ zig build run
that steep sprint likes the road
the sprint wins the steep climb
every rider can recover
the race will recover
that bunch sees every young road
the sprint will ride with that tired bunch
the rider wins the sprint
the ride can climb near that road   (not a sentence)
```

These are new sentences: it was never given a list to choose from. The meaning is nonsense (a race that recovers), as the grammar's own is.
But look at the last one, which the grammar doesn't allow. In its patterns, a sentence with `near` or `with` has an
adjective in front of exactly one of its nouns, and this one has none.

The writer couldn't have known. When it chose `road` it saw five words back, `ride can climb near that`. Whether there had been an
adjective before `ride` was one word too far away.

## More to look back on

So give it more or less context, and measure:

```text
$ zig build run -- compare
words back   loss   choices   sentences the grammar allows
         1  1.748      5.74    113 of 1000
         2  1.651      5.21    261 of 1000
         3  1.526      4.60    566 of 1000
         5  1.458      4.30    808 of 1000
the grammar  1.414     4.11
```

Each word of context helps. But every one also adds 8 × 32 weights, and the writer has to learn each place separately. For a page of text
this design would be hopeless. Today's models use **attention** instead: for each word, the network works out which
of the earlier words matter, and looks at those, however far back they are.

## The mathematics: how good could it be?

A loss of 1.458 means little by itself. Two ways to read it.

**Perplexity** is `e^loss`, the `choices` column. A guess among `n` equal choices has a loss of `ln(n)`, so `e^loss`
turns it back: a loss of 1.458 is as uncertain as choosing among 4.30 equally likely words. It started at 24.

**The floor.** The next word is chance, so no model can have a loss of 0. But this grammar is known, so you can work out how much chance there is.
A whole sentence's loss is a sum, because the chances of its words multiply:

```text
P(sentence) = P(word 1) × P(word 2 | word 1) × P(word 3 | words 1 and 2) × …
-ln P(sentence) = the losses of its words, added up
```

The grammar picks one of 6 patterns, then a word for each place: one of 3 determiners, 8 nouns, 4 adjectives and so
on, all equally likely. The first pattern, for example, costs

```text
ln(6) + ln(3) + ln(8) + ln(3) + ln(3) + ln(8)  =  1.792 + 3 × 1.099 + 2 × 2.079  =  9.246
```

for five words and the edge. Add up all six patterns, 60.79, and divide by their 43 places: **1.414**. That average surprise is
called the **entropy**. No writer can stay below it in the long run, whatever its size.

<<< @/code/projects/neuro/steps/10-writer/src/corpus.zig#floor

So the writer with five words back is 0.044 above the best possible, and the rest is what it can't see. For real language nobody
knows the floor. People compare models with each other instead, on the same held-out text.

## What you built

A neuron, a line that learns, arrays, layers, softmax and cross-entropy, backpropagation, tables, a corpus with a
baseline, word vectors, a tagger and a language model: about 1,200 lines of Zig, tests included, with no dependencies.

| To go further | Read or build |
|---|---|
| Slopes for any formula, not only this network | **automatic differentiation**: record each operation, then walk the record backwards |
| Real text | a corpus labelled by people, and a way to read words outside the vocabulary |
| Longer context | **attention**, and the transformer built from it |
| Speed | batches through `Matrix.mul`, BLAS, then the GPU |

[ZML](https://github.com/zml/zml) is a project in Zig for running large models on GPUs and other accelerators, worth
reading once you know what each part is for.

::: tip Try it
Before `softmax`, divide every score by a **temperature**. At 0.5 the writer is careful, at 2 it's wild. What does it do
to the count of allowed sentences?
:::

## In the project

`src/writer.zig` is new, and `main` has a command for each thing `neuro` can do:

<<< @/code/projects/neuro/steps/10-writer/src/main.zig#write

<<< @/code/projects/neuro/steps/10-writer/src/main.zig#compare

The held-out loss, for the comparison:

<<< @/code/projects/neuro/steps/10-writer/src/writer.zig#test-loss

<<< @/code/projects/neuro/steps/10-writer/src/writer.zig#test

The project's files:

::: code-group
<<< @/code/projects/neuro/steps/10-writer/src/writer.zig [writer.zig]
<<< @/code/projects/neuro/steps/10-writer/src/model.zig [model.zig]
<<< @/code/projects/neuro/steps/10-writer/src/net.zig [net.zig]
<<< @/code/projects/neuro/steps/10-writer/src/layer.zig [layer.zig]
<<< @/code/projects/neuro/steps/10-writer/src/probability.zig [probability.zig]
<<< @/code/projects/neuro/steps/10-writer/src/matrix.zig [matrix.zig]
<<< @/code/projects/neuro/steps/10-writer/src/corpus.zig [corpus.zig]
<<< @/code/projects/neuro/steps/10-writer/src/tagger.zig [tagger.zig]
<<< @/code/projects/neuro/steps/10-writer/src/main.zig [main.zig]
<<< @/code/projects/neuro/steps/10-writer/build.zig [build.zig]
<<< @/code/projects/neuro/steps/10-writer/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/neural-network/10-a-writer) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
