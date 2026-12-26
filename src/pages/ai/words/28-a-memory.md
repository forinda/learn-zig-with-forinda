---
title: "A memory"
description: "A network that reads one word after another and keeps what matters in eight numbers. It looks back as far as it likes, and learns through time."
group: "Words"
order: 2
step: 28-a-memory
---

# A memory

What comes next?

- the rider can climb near the …
- the **fast** rider can climb near the …

In the small grammar from [Words to learn from](/projects/neural-network/08-words), each long sentence has exactly one adjective. In the first one, it's still missing. So now comes "steep", or "young". In the second one, it's already there, right at the start. So only a noun fits: "road".

Your [writer](/projects/neural-network/10-a-writer) couldn't know that. It always sees the last five words, and for both sentences they're the same: "rider can climb near the". You could give it six. But then somebody writes a longer sentence. And each further word needs more weights.

## Read, and remember

You don't read like that either. You read word by word, and keep in mind what matters. That's something a network can do too. It gets a **memory**: a few numbers, here eight. With each word, new numbers are made from the old ones and the word:

$$
h_{\text{new}} = \tanh(x\,W + h_{\text{old}}\,U + b)
$$

You know nearly all of this from a normal layer: the word $x$ times weights, plus a bias, bent with tanh. Only $h_{\text{old}}\,U$ is new. There, the old memory goes in as well, with weights of its own.

By hand, with a memory of a single number, $U = 0.5$, and no bias. The first word counts 1, the second one 0:

- after the first word: $\tanh(1 + 0.5 \cdot 0) = 0.76$
- after the second one: $\tanh(0 + 0.5 \cdot 0.76) = 0.36$

The second word added nothing. But the 0.36 is still there, as a trace of the first one.

From the memory, another layer calculates the scores for the next word, as before. This kind of network is called **recurrent**, RNN for short. Here's one that has already learned:

<play-reading />

After "every", either a noun or an adjective can come. After "every bunch", it has to be something with a verb. The network has never seen these four sentences. Compare the bars before and after each word: some flip over, others hardly move.

And does it know about the adjective?

| It has read                       | Adjective | Noun  |
| --------------------------------- | --------- | ----- |
| the rider can climb near the      | 96.8%     | 2.8%  |
| the fast rider can climb near the | 1.8%      | 98.2% |

Five words later, it still knows about "fast". Nobody told it that this matters.

## The same weights every time

There's something beautiful about this. The network has 480 weights, no matter how long the text is. For the first word it uses the same ones as for the hundredth. The filters in [Convolutions](/ai/images/24-convolutions) worked at every place of a picture. These here work at every moment.

## Learning through time

But how does it learn that? If it guesses wrong at the seventh word, maybe it should have remembered something at the second.

Think of it like this. You write down every step, one next to the other. Then a network for seven words is simply one with seven layers. They all have the same weights, but that doesn't matter. The slope goes back through all of them, as always:

<play-rewind />

It's called **backpropagation through time**. And you don't have to program anything for it! Your [graph](/ai/deeper-networks/18-autograd#used-twice) already knows what to do with a number that's used more than once: all its slopes are added up.

The orange bars show how much a small change at this moment would matter for the last guess. It differs from sentence to sentence, and sometimes a word in the middle has the highest bar. But over 919 long sentences, the last word before the guess had 27% of all the slope on average, and the first one 8%. The further back, the less arrives. Remember that. It becomes a problem in the next step.

## How well does it write?

```text
480 weights, a memory of 8 numbers
batches   what it learned   others   right sentences
    200             1.454    1.451       798 of 1000
    400             1.425    1.427       935 of 1000
    600             1.427    1.425       955 of 1000
    800             1.418    1.422       959 of 1000
   1000             1.420    1.422       963 of 1000
the best possible: 1.414
```

And the writer with its five words, on the same sentences:

|                 | Weights | Loss on others | Right sentences |
| --------------- | ------- | -------------- | --------------- |
| Sees five words | 2,296   | 1.458          | 808 of 1000     |
| Has a memory    | 480     | 1.422          | 963 of 1000     |

It has only a fifth of the weights, and gets nearly to the best loss that's possible with this grammar. In fairness: it has read about seven times as many words. But that isn't the reason. I let the old writer read twenty times as much as before, and it got no better (1.520, and 803 right sentences).

You can watch it learn:

<play-writing />

After 30 batches, it already puts a noun or an adjective after "the" 87% of the time, and after 100 batches, 99%. But it still has no idea whether there has been an adjective: with "fast" at the start, it gives another one 40%, and without it 38%. After 300 batches, it's 5% and 90%. What follows directly is learned first, and what has to be remembered comes later.

More memory isn't always better, by the way. With 32 numbers and more training, the loss on others went **up** to 1.487. It had room enough to learn by heart which sentences come up in its examples. The missing ones then seemed impossible to it.

::: tip Try it
Go through a long sentence in the first figure, word by word. Can you find a bar that shows whether there has already been an adjective? It may be hidden in several of them.
:::

## In the project

`Recurrent` has five grids of weights. `read` is the formula from above, for several texts at once:

<<< @/code/projects/ai/steps/28-a-memory/src/memory.zig#recurrent

In `cost`, the loop over the words builds the long graph. `leaves` puts the weights into it only once, before the loop. So each step uses the same ones, and all slopes arrive at the same place.

To learn, it reads sentences one after another, with a dot in between, 32 words at a time:

<<< @/code/projects/ai/steps/28-a-memory/src/memory.zig#stream

To write, you don't need any slopes, so `Reader` works without a graph. It keeps only the eight numbers:

<<< @/code/projects/ai/steps/28-a-memory/src/memory.zig#writer

And this is where the bars in the second figure come from:

<<< @/code/projects/ai/steps/28-a-memory/src/memory.zig#influence

```sh
zig build run -Doptimize=ReleaseFast    # learns, and writes five sentences
zig build run -- read                   # the memory, word by word
zig build run -- back                   # the slope goes back through time
zig build run -- learn                  # a new network, from nonsense to sentences
zig build run -- write                  # it writes and writes
```

There are two ways through this network now, one with a graph and one without. So one test checks that both give the same probabilities. Another one compares the slopes through time with measured ones:

<<< @/code/projects/ai/steps/28-a-memory/src/memory.zig#test

`memory.zig` is new in this step, `corpus.zig` comes from the neural network project, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/28-a-memory`.

::: code-group
<<< @/code/projects/ai/steps/28-a-memory/src/memory.zig [memory.zig]
<<< @/code/projects/ai/steps/28-a-memory/src/corpus.zig [corpus.zig]
<<< @/code/projects/ai/steps/28-a-memory/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/words/28-a-memory) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
