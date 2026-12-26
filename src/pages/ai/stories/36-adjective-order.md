---
title: "The order of adjectives"
description: "English puts adjectives in a fixed order and almost nobody is taught it. Can a network find the rule in examples, for kinds of adjective it never saw standing together?"
group: "Stories"
order: 2
step: 36-adjective-order
---

# The order of adjectives

Read these two out loud:

```text
the lovely little old round green French wooden racing knife
the French racing lovely wooden green old round little knife
```

The first one is fine. The second is wrong, and it's wrong in a way you heard before you finished reading it. Both have the same eight adjectives and the same noun, so whatever is wrong is only the order.

English puts adjectives in this order: **opinion, size, age, shape, colour, origin, material, purpose**. Almost no English speaker is taught it, and almost none can say it. They hear a phrase that breaks it and call it wrong without knowing which rule it broke.

<play-rungs />

A phrase takes some of the eight rungs and skips the rest, but it never reorders them. "the tall green knife" is right because size comes before colour, and "the green tall knife" is wrong for the same reason.

This step asks whether a network can find that rule in examples. It's a small question with a sharp edge, because there are two very different ways to be right about it, and one of them is cheating.

## A small language

Four adjectives of each kind, eight nouns, three words to start with, and a full stop: 44 words.

<<< @/code/projects/ai/steps/36-adjective-order/src/adjectives.zig#words

A phrase is a start, two to four adjectives of different kinds, and a noun. `inOrder` picks kinds and puts them in order; `swapped` takes a right phrase and swaps two of its adjectives, which always makes a wrong one.

```text
the tiny new flat sleeping bird
that lovely ancient Dutch cup
the silly round black hat
```

## The cheap way

Before any network, here's what you get from counting. Go through the training phrases, and for every pair of adjectives in one, record that this word came before that word. To judge a new phrase, look at each pair in it: if any pair is the wrong way round from what you recorded, say wrong.

<<< @/code/projects/ai/steps/36-adjective-order/src/adjectives.zig#table

This does very well. On phrases of three adjectives it gets **100%** right. It has seen every one of the 32 adjectives beside every other, thousands of times, so it knows every pair by heart.

And it has learned nothing. There are 32 × 31 ÷ 2 = 496 pairs of adjectives, and the table holds 496 separate facts. Ask it about a pair it hasn't seen and it has nothing at all to say.

## The sharp edge

So hold two pairs of kinds back. While training, never show a **size** adjective and a **colour** one in the same phrase, and never show an **age** one with a **material** one. Everything else is fair game.

<<< @/code/projects/ai/steps/36-adjective-order/src/adjectives.zig#held-out

About a fifth of three-adjective phrases hold such a pair, and those are thrown away. The rest still cover six of the eight kinds against each other, so the order is all still there to be found — just never in those two places.

Now test on phrases whose **only** two adjectives are a held-back pair. "the tall green knife" is one. Counting has no record of `tall` before `green`, nor of `green` before `tall`, so it is reduced to tossing a coin, and it lands on **50%**.

## Teaching it to write, not to judge

Here's the turn that makes this step worth doing. We don't train anything to answer right or wrong. We train the [tiny GPT from step 34](/ai/attention/34-a-tiny-gpt) to **write phrases**, on nothing but right ones, exactly as it learned to write sentences.

<<< @/code/projects/ai/steps/36-adjective-order/src/order.zig#learn

Nothing in there mentions judging. It is next-word guessing and nothing else: read `. the tall`, guess `green`; read `. the tall green`, guess `knife`. Every word of every phrase is one thing to learn from, which is a far thicker signal than a single yes or no per phrase would be.

Then the judge is built out of the writer. Give it a phrase and add up the logs of the chances it gave each word: that's how surprised it is. Give it the same words swapped and do it again. The phrase it is less surprised by is its answer.

<<< @/code/projects/ai/steps/36-adjective-order/src/order.zig#judge

<play-twoways />

The gap is worth looking at. The two phrases hold exactly the same words, so nothing but the order can move the number, and it moves by three or four. The network is not slightly in favour of the right order; it finds the wrong one several times less likely.

## What it does

Four networks, 800 batches of 32 phrases each, about four seconds:

```text
the right order picked, of two

              network                          counting
network  2 adj  3 adj  4 adj  kinds never seen   seen  never seen
      1   100%    100%    100%               100%    100%          50%
      2   100%    100%    100%               100%    100%          49%
      3   100%    100%    100%               100%    100%          49%
      4   100%    100%    100%               100%    100%          51%
```

The last two columns are the point. On the pairs of kinds it never saw standing together, counting is at a coin toss and the network is right every time.

<play-never />

## A single order, not a list of pairs

Why can it do that? Because there are two ways to be right, and it picked the other one.

Counting learns 496 pairs. The network has only 7,760 weights for a job that spans 44 words, so there isn't room to store a phrase book; what fits is **one order**, a place on a line for each kind, with the word put before whatever sits further along. It never saw size beside colour, but it saw size beside shape and colour beside origin, and one line through all of those puts size before colour too.

That's testable. For all 56 ordered pairs of kinds, take all 16 pairs of their words and ask which way round the network puts them:

<<< @/code/projects/ai/steps/36-adjective-order/src/order.zig#ladder

```text
of the 56 pairs of kinds, how many the network has the wrong way round
      1     0
      2     0
      3     0
      4     0
```

All 56, in all four networks. The ladder is complete, including the two rungs nothing showed it.

## Where it is thinner than it looks

Two honest numbers.

First, the writer still writes a wrong phrase now and then. Of 1,000 phrases it wrote by itself, **975** were in the right order. It knows the order well enough to judge every pair correctly and still trips while writing, because writing means picking from the chances, and a small chance comes up sometimes.

Second, train it on phrases of exactly **two** adjectives and it still gets every held-back pair right, but on longer phrases it slips to 92% and 90%:

```text
batches  only 2 adj  seed  3 adj  4 adj  unseen kinds  rungs wrong of 56
    800        true    36    92%     90%          100%                 0
    800        true    37    97%     93%          100%                 0
```

Every pair in those phrases is one it would get right on its own, and the phrase as a whole still goes wrong, so judging four adjectives at once is not the same job as judging each pair. Showing it longer phrases fixes it; 100 batches of mixed lengths are enough for the full ladder.

::: tip Try it
In the second figure, walk the second kind from size all the way to purpose and watch the gap. Is the network more sure about kinds that sit far apart on the ladder than about neighbours? And in the last figure, run it a few times: counting doesn't land on 20 of 40 each time, it wanders, which is what guessing looks like.
:::

## In the project

The words, the phrases and the kinds held back:

<<< @/code/projects/ai/steps/36-adjective-order/src/adjectives.zig#phrase

Judging by surprise, and the ladder of kinds:

<<< @/code/projects/ai/steps/36-adjective-order/src/order.zig#judge

```sh
zig build run -Doptimize=ReleaseFast             # four networks against counting, in a few seconds
zig build run -Doptimize=ReleaseFast -- write    # it writes phrases of its own
zig build run -Doptimize=ReleaseFast -- judge    # two orders, and how surprised it is by each
zig build run -Doptimize=ReleaseFast -- ladder   # all 56 pairs of kinds, filling in
zig build run -Doptimize=ReleaseFast -- unseen   # the two judges on kinds that never stood together
```

The tests cover the phrases and the counting table. One of them pins down what the held-back pairs mean:

<<< @/code/projects/ai/steps/36-adjective-order/src/adjectives.zig#test

`adjectives.zig` and `order.zig` are new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/36-adjective-order`.

::: code-group
<<< @/code/projects/ai/steps/36-adjective-order/src/adjectives.zig [adjectives.zig]
<<< @/code/projects/ai/steps/36-adjective-order/src/order.zig [order.zig]
<<< @/code/projects/ai/steps/36-adjective-order/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/stories/36-adjective-order) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
