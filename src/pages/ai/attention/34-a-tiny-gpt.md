---
title: "A tiny GPT"
description: "All the parts together: words go in, and chances for the next word come out. And then six checks that show whether it's really right."
group: "Attention"
order: 5
step: 34-a-tiny-gpt
---

# A tiny GPT

"that rider …" What comes next?

You now have all the parts that you need to build a network that answers this the way large language models do. It's called a **GPT**: a *generative pre-trained transformer*. Generative, because it writes. Pre-trained, because it has read a lot before. And you've built the [transformer](/ai/attention/33-a-transformer-block) yourself.

<play-gpt />

This one is really running in your browser. It has 7,120 weights and has learned from 32,000 sentences of our [small grammar](/ai/words/28-a-memory).

## From words to chances

Only four things happen, from the first word to the chances for the next one:

1. Each word gets its **vector** of 16 numbers.
2. Two **blocks**, one after the other, look back and think.
3. One last time, everything is **levelled**.
4. A final grid turns the 16 numbers into 24 **scores**, one for each word. `softmax` makes chances out of them.

To write, you draw a word by these chances, add it to the text, and start again from the top. The network makes only one word at a time. It never plans a sentence.

GPT-2, from 2019, has the same parts. It's just larger:

<play-budget />

With 50,257 words, vectors of 768 numbers and 12 blocks, our formula gives 162 million weights. GPT-2 small has 124 million. The main difference: it uses the same grid for the words at the start and the scores at the end, and saves about 39 million that way.

If the vectors are twice as long, the blocks have about four times as many weights. That's why large models get so expensive.

## How do you know it's right?

A network with a mistake often still learns something. It writes sentences, only worse ones, and nobody tells you why. So check it, from simple to hard.

**1. At first, it knows nothing.** All scores start at 0. So each of the 24 words is equally likely, and the loss has to be $\ln 24 = 3.178$. It's exactly that.

**2. All slopes agree with measured ones.** Move a weight a tiny bit, and measure how the loss changes. This finds mistakes in the graph.

**3. Nobody looks ahead.** Change the fourth word. The scores after the first three must stay the same, down to the last digit.

**4. It can learn four sentences by heart.** If it can't even do that, something's broken. But the loss doesn't get to 0, because nobody can know which of the four comes. The lowest possible loss is about 0.2:

```text
four sentences by heart
network    loss   at best
      1   0.200     0.199
      2   0.188     0.186
      3   0.176     0.175
      4   0.217     0.216
```

This check found a mistake while I was writing it, but not in the network. The loss went *below* what I had worked out as the lowest one. That can't be, so my formula was wrong. I hadn't thought of the fact that each word in a short sentence counts for more.

**5. It gets close to the floor, but not below it.** We made the grammar ourselves, so we know how much of it is pure chance: 1.414. Nobody can do better in the long run. If your network does, don't celebrate. It can see the answer somewhere:

<play-check />

The network that peeks has a tiny mistake. At each place, it already gets the word that it should guess. Its loss is wonderful, and it can't write at all.

**6. It writes sentences that the grammar allows.** Of 1,000 new ones, 986 to 990 are right.

| Network | Weights | Right sentences |
| --- | --- | --- |
| Sees five words | 2,296 | 808 of 1000 |
| Has a memory | 480 | 963 of 1000 |
| **Tiny GPT** | 7,120 | about 988 of 1000 |

The GPT is the best one, but it also has by far the most weights. For such short sentences, a small memory is nearly enough. The GPT's strength is long texts.

## One result didn't fit

I trained four networks. On sentences they had learned from, all were good. On those that were held out, two of them weren't:

```text
the whole grammar
network   known sentences   others   allowed, of 1000
      1             1.416    1.503                988
      2             1.422    1.417                986
      3             1.418    1.414                990
      4             1.419    1.451                987
grammar             1.414    1.414               1000
```

Why? There are only 48 short sentences like "the rider can recover", and about one in five is held out. So I asked each network how likely "recover" is after "the rider can", for all 48:

```text
"recover" after "the rider can"
network   known   held out
      1     71%        19%
      2     61%        58%
      3     65%        59%
      4     67%        29%
```

Networks 1 and 4 have learned by heart which short sentences **never come**. They take the gaps in their training for a rule. That's [overfitting](/ai/learning-from-data/15-overfitting), and only the held-out sentences show it. Networks 2 and 3 started from other random weights, and they were lucky.

So don't trust a single number from a single training. And if something doesn't fit, look for the reason.

::: tip Try it
In the first figure, go through a sentence with "can" or "will". What does the network expect after it? And how sure is it that a sentence is over?
:::

## In the project

The whole GPT is short, because the blocks do the work:

<<< @/code/projects/ai/steps/34-a-tiny-gpt/src/gpt.zig#gpt

The lowest loss for a few sentences by heart, with the formula that's now right:

<<< @/code/projects/ai/steps/34-a-tiny-gpt/src/gpt.zig#by-heart

And the network that peeks. Five lines are enough for a mistake that looks like a triumph:

<<< @/code/projects/ai/steps/34-a-tiny-gpt/src/gpt.zig#peeker

```sh
zig build run -Doptimize=ReleaseFast            # all tables, four networks side by side, in a few seconds
zig build run -Doptimize=ReleaseFast -- write   # a trained network writes one sentence after another
zig build run -Doptimize=ReleaseFast -- learn   # the loss comes down, and the sentences get better
zig build run -Doptimize=ReleaseFast -- heart   # four sentences by heart
zig build run -Doptimize=ReleaseFast -- peek    # a right network and one that peeks
```

The tests are the first four checks:

<<< @/code/projects/ai/steps/34-a-tiny-gpt/src/gpt.zig#test

`gpt.zig` is new in this step, and `sentences.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/34-a-tiny-gpt`.

::: code-group
<<< @/code/projects/ai/steps/34-a-tiny-gpt/src/gpt.zig [gpt.zig]
<<< @/code/projects/ai/steps/34-a-tiny-gpt/src/sentences.zig [sentences.zig]
<<< @/code/projects/ai/steps/34-a-tiny-gpt/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/attention/34-a-tiny-gpt) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
