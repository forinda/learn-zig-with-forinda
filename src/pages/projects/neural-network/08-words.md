---
title: "Words to learn from"
description: "Parts of speech, words as numbers, a small grammar that writes labelled sentences, keeping some data away for the test, and a baseline: the score a network has to beat, worked out on paper first."
group: "A neural network"
order: 8
step: 08-corpus
---

# Words to learn from

Now the language. The first task is **part-of-speech tagging**: say for each word of a sentence whether it's a noun, a
verb, an adjective and so on.

```text
the   rider   can         climb   with          that         team
det.  noun    auxiliary   verb    preposition   determiner   noun
```

It looks like a job for a dictionary. The trouble is words like `climb`:

```text
the rider can climb        climb is a verb
the rider likes the climb  climb is a noun
```

Same letters, different job. Only the words around it say which, so a program that looks at one word at a time can't
always be right.

## Where the examples come from

Learning needs labelled sentences: a **corpus**. Real ones were labelled by people, over years, and hold hundreds of
thousands of words. For now the examples come from a small **grammar** that writes sentences and knows each word's
job:

<<< @/code/projects/neuro/steps/08-corpus/src/corpus.zig#grammar

That has a big advantage while you're learning. You know exactly what there is to be learned, so you can work out how good a
model *could* be, and see how close yours gets. It has a cost too: these sentences are far tidier than real English, so
a high score here isn't a high score there.

## Words as numbers

A network reads numbers, so each word gets one: its place in the **vocabulary**.

<<< @/code/projects/neuro/steps/08-corpus/src/corpus.zig#words

Word 0 isn't a word. It's the **edge** of a sentence, what comes before the first word and after the last, so that
even the first word has a neighbour. A word that isn't in the list is `null`: this network can't know anything about
it.

These numbers are only names. `climb` is 12 and `rider` is 8, and that doesn't make `climb` one and a half `rider`s.
Feeding the numbers themselves to a neuron would claim that it does. [The next step](/projects/neural-network/09-a-tagger)
gives each word a better set of numbers.

## Look before you train

The grammar writes 2,000 sentences as CSV, and the table from [the last step](/projects/neural-network/07-tables)
looks at them:

```text
$ zig build run
the first sentence, of 12387 rows
sentence    word        tag         one
0.0         the         determiner  1.0
0.0         sprint      noun        1.0
0.0         wins        verb        1.0
0.0         the         determiner  1.0
0.0         sprint      noun        1.0

rows for each part of speech
determiner    3692
noun          3692
verb          2000
adjective     1359
auxiliary      976
preposition    668
```

A quick check on paper: every sentence has exactly one verb, so 2,000 sentences should have 2,000 verbs. They do. Every noun has
a determiner, and those two counts match as well. If they hadn't, there'd be a bug in the data, and this is the cheapest moment to
find it.

## Keep some data away

How do you know whether a model learned, or remembered? Give it sentences it has never seen. So part of the data is
**held out**: never trained on, used only for the test. Scoring a model on its training data is like giving students
the exam to study from.

The usual way is to shuffle, and cut off a fifth. These sentences are written on the fly, and the same one can come up twice, once
on each side. So the sentence itself decides: its [checksum](/projects/kv-database/01-a-log) divided by five leaves 0
for about one in five, and always for the same ones:

<<< @/code/projects/neuro/steps/08-corpus/src/corpus.zig#held-out

## The mathematics: a baseline

Before building something clever, build the simplest thing that could work, and score it. That's a **baseline**. For
tagging, it's: count how often each word was each part of speech, and always answer the most frequent.

<<< @/code/projects/neuro/steps/08-corpus/src/baseline.zig#baseline

The counts are a matrix, a row for each word and a column for each part of speech, and the answer is `argMax` of a
row. It's counting that estimates a **conditional probability**, the chance of one thing given another:

```text
P(noun | climb)  =  times climb was a noun / times climb appeared  =  466 / (466 + 152)  =  0.75
```

Read the bar as "given". For this grammar you can work out what those chances really are. Take the six patterns:

- They hold 11 nouns in all. Half of the eight nouns are ambiguous words, so on average that's 5.5 ambiguous nouns.
- Two patterns have a verb from the same four words: 2 ambiguous verbs.

So an ambiguous word is a noun 5.5 times in 7.5, which is 73.3%. Always answering "noun" is right that often. And over all 37 places in the six patterns, the
baseline is wrong at 2: right 35 / 37 = 94.6% of the time. Now run it:

```text
            noun  verb
climb        466   152
sprint       447   173
race         461   169
ride         492   157

baseline: 94.7% of all words, 73.3% of the ambiguous ones
```

The prediction holds. And look at the first number: **94.7% with no learning at all**. Someone who only reports "my
network gets 95%" may have built nothing. That's why the ambiguous words are scored on their own, and why every
model needs a baseline next to it.

<<< @/code/projects/neuro/steps/08-corpus/src/baseline.zig#score

::: tip Try it
Add the word `attack` to the nouns that are also verbs. The slots hold ranges of word numbers, so which ones change?
:::

## In the project

A sentence, drawn from a random pattern:

<<< @/code/projects/neuro/steps/08-corpus/src/corpus.zig#sentence

`main` writes the CSV, reads it back as a table, and scores the baseline:

<<< @/code/projects/neuro/steps/08-corpus/src/main.zig#look

<<< @/code/projects/neuro/steps/08-corpus/src/main.zig#baseline

The project's files:

::: code-group
<<< @/code/projects/neuro/steps/08-corpus/src/corpus.zig [corpus.zig]
<<< @/code/projects/neuro/steps/08-corpus/src/baseline.zig [baseline.zig]
<<< @/code/projects/neuro/steps/08-corpus/src/table.zig [table.zig]
<<< @/code/projects/neuro/steps/08-corpus/src/matrix.zig [matrix.zig]
<<< @/code/projects/neuro/steps/08-corpus/src/main.zig [main.zig]
<<< @/code/projects/neuro/steps/08-corpus/build.zig [build.zig]
<<< @/code/projects/neuro/steps/08-corpus/build.zig.zon [build.zig.zon]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/neural-network/08-words) Quizzes on what you just read, a snippet to predict, a bug to fix, and
this step to build yourself.
:::
