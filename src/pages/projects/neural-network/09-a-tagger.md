---
title: "A tagger"
description: "Words as lists of numbers the network learns for itself, a window of neighbours, training one word at a time, a learning curve against the baseline, and measuring how alike two words have become."
group: "A neural network"
order: 9
step: 09-tagger
---

# A tagger

Everything is ready: a network that learns, words with labels, and a score to beat, 73.3% on the words that can be a
noun or a verb. Two ideas join them: numbers that describe a word, and a look at its neighbours.

## Words as vectors

A word's number is only a name, so give each word a **list** of numbers instead, eight of them. Keep the lists in a
matrix with a row for each word. To read a word, take its row. These lists are called **embeddings**, or word vectors.

What should the numbers be? Nobody chooses. They start as small random numbers, and are learned, like weights. In
fact they *are* weights. Write a word as a row of zeros with a single 1 at the word's place (**one-hot**), and
multiply it by the matrix:

```text
              0.1  0.4
[0, 1, 0]  ×  0.7 -0.2   =  [0.7, -0.2]        row 1, copied out
              0.3  0.9
```

The multiplication picks a row. So looking up a row is a layer without a bias, done without multiplying by all those
zeros. That settles how it learns too. The slopes for a layer's inputs are what `Net.backward` gives back, and they
go to the rows that were read. The other words weren't involved, so they don't move.

<<< @/code/projects/neuro/steps/09-tagger/src/model.zig#model

<<< @/code/projects/neuro/steps/09-tagger/src/model.zig#learn

## A window

To tag a word, the network reads three: the one before, the word itself, and the one after. Their rows are joined, 3 × 8 = 24
numbers, and go into the network:

```mermaid
flowchart LR
  C["can → 8 numbers"] --> J["24 numbers"]
  D["climb → 8 numbers"] --> J
  E["with → 8 numbers"] --> J
  J --> H["32 hidden neurons<br/>and the bend"]
  H --> S["7 scores"]
  S --> P["probabilities:<br/>verb is highest"]
```

<<< @/code/projects/neuro/steps/09-tagger/src/tagger.zig#window

Count what it learns:

```text
word vectors    24 × 8        = 192
hidden layer    24 × 32 + 32  = 800
output layer    32 × 7 + 7    = 231        1,223 numbers
```

(The seventh answer is the edge. It's never right, and the network learns that too.)

## Training

Read a word, compare, take a step, go to the next word. Taking a step after every single example is called **stochastic**
gradient descent, "stochastic" meaning by chance. One word's slope points only roughly downhill for all words, but
the steps are cheap, and the errors average out.

<<< @/code/projects/neuro/steps/09-tagger/src/tagger.zig#train

After every batch of training, the score on 1,000 held-out sentences. This table is a **learning curve**:

```text
$ zig build run
sentences   loss   all words   ambiguous
        0  1.946       12.5%       10.7%
       25  1.505       71.8%       96.5%
       50  0.507       93.9%      100.0%
      100  0.144      100.0%      100.0%
      200  0.027      100.0%      100.0%
      500  0.006      100.0%      100.0%
     2000  0.001      100.0%      100.0%
```

It starts at `ln(7)` = 1.946, a guess among seven. After 50 sentences it already beats the baseline on the ambiguous
words, 100% to 73.3%. Look at the row before, though: at 25 sentences it's *worse* than the baseline over all words.
A network needs data before it beats counting.

```text
the/determiner rider/noun can/auxiliary climb/verb with/preposition that/determiner team/noun
```

Why does the loss keep falling after every answer is right? The answer is right when the correct probability is the
largest, 0.4 may do. The loss wants it to be 1.

### Is 100% believable?

A perfect score should make you suspicious. Usually it means test data leaked into the training. Here there's a
better reason: in this grammar, the neighbours always settle it. A verb from those four words always comes after `can` or
`will`, and a noun never does. The network found that rule from examples.

Real English isn't so kind. Good taggers there get about 97% of words right, the unusual ones are where the rest go, and this
network can't read a word outside its 23. The method carries over. The score doesn't.

## The mathematics: what the numbers mean

Training pushed each word's numbers around for one purpose, telling the parts of speech apart. Compare them, with the
angle formula from [step 1](/projects/neural-network/01-a-neuron), solved for the cosine:

```text
cos(angle) = a · b / (|a| × |b|)        1: same direction    0: unrelated    -1: opposite
```

<<< @/code/projects/neuro/steps/09-tagger/src/model.zig#similarity

```text
how alike the words' numbers are
can    will    0.99
rider  team    0.89
climb  sprint  0.97
climb  rider   0.81
rider  the    -0.10
```

`can` and `will` ended up almost the same, because they're used the same way. `climb` is closer to `sprint`, another word that
can be both, than to `rider`, which is always a noun. Nobody told the network any of that. Words used alike get
similar slopes, so they drift to similar places. Large language models start with vectors like these, with thousands of
numbers for each word instead of eight.

::: tip Try it
Train on the same 20 sentences again and again, and score both those and the held-out ones. The gap between the two is
**overfitting**: remembering instead of learning.
:::

## In the project

Someone can type a sentence, and a word the network has never met is an error rather than a wild guess:

<<< @/code/projects/neuro/steps/09-tagger/src/tagger.zig#read

```text
$ zig build run -- "the bicycle"
can't read "the bicycle": UnknownWord
```

<<< @/code/projects/neuro/steps/09-tagger/src/main.zig#train

<<< @/code/projects/neuro/steps/09-tagger/src/tagger.zig#test

The project's files:

::: code-group
<<< @/code/projects/neuro/steps/09-tagger/src/model.zig [model.zig]
<<< @/code/projects/neuro/steps/09-tagger/src/tagger.zig [tagger.zig]
<<< @/code/projects/neuro/steps/09-tagger/src/net.zig [net.zig]
<<< @/code/projects/neuro/steps/09-tagger/src/corpus.zig [corpus.zig]
<<< @/code/projects/neuro/steps/09-tagger/src/baseline.zig [baseline.zig]
<<< @/code/projects/neuro/steps/09-tagger/src/main.zig [main.zig]
<<< @/code/projects/neuro/steps/09-tagger/build.zig [build.zig]
<<< @/code/projects/neuro/steps/09-tagger/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/neural-network/09-a-tagger) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
