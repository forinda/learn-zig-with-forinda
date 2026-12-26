---
title: "One attention head"
description: "Every word asks a question, and looks back at all the words before it. A hundred steps are then no further than one."
group: "Attention"
order: 1
step: 30-one-attention-head
---

# One attention head

How do you find a word on a page you've already read? You don't recite everything from memory. You look back.

In [Why it forgets](/ai/words/29-why-it-forgets), a network had to squeeze everything through a small memory, word by word. From 100 steps back, none of ten networks learned to recall the first word. Now each word may look back at all the others **directly**. Here's the same test again:

| Steps back | With a memory | With attention |
|---|---|---|
| 5 | 10 of 10 | 10 of 10 |
| 20 | 5 of 10 | 10 of 10 |
| 100 | 0 of 10 | 10 of 10 |

This is the idea behind all large language models of today. And it's only a few lines long.

## Question, label, value

Think of a library. You come with a **question**: something about bicycles. Each book has a **label** on its back. You compare your question with the labels, and take the book that fits. What you take home is what's inside: its **value**.

In attention, each word does all three things. From its vector, three grids of weights make three new ones:

- the question: what am I looking for?
- the label: what have I got to offer?
- the value: what do I hand over, if somebody picks me?

In papers they're called query, key and value, or Q, K and V.

How well do a question and a label fit together? You know a measure for that: the [dot product](/maths/vectors/09-dot-product). It's large when two arrows point in the same direction.

But the head doesn't take just one book. It takes a bit of each, and most from the one that fits best. That's what the softmax is for. By hand, with three words whose labels fit the question with 2, 1 and 0:

- the powers: $e^2 = 7.39$, $e^1 = 2.72$, $e^0 = 1$, together 11.11
- the shares: 66.5%, 24.5% and 9%

If the three words hand over 10, 20 and 30, the head finds $0.665 \cdot 10 + 0.245 \cdot 20 + 0.09 \cdot 30 = 14.25$.

<play-ask />

Why not simply take the best one? Because then there'd be no slope. If you move the question a tiny bit, the best one usually stays the best, and nothing changes. With shares, each small movement changes the result a little. So it can learn where to look.

## Don't look ahead

The network should guess the next word. If it could see that word, guessing would be easy, and it would learn nothing. So each word only sees those before it, and itself. All later ones get a share of 0. This is called a **mask**.

It has a nice side effect. Each word of a text is an exercise of its own, all in one go: what comes after the first word, after the first two, after the first three?

Here's a head that has learned the test from the last step. It should name the colour at the beginning:

<play-glance />

It learned only with texts where the colour was 12 steps back. Then I gave it texts where it was 300 steps back, and it got 200 of 200 right. Distance simply makes no difference to it.

## Keep the scores small

There's one more little thing. A dot product adds up as many products as there are numbers in the arrows. The more there are, the larger the scores get. With random arrows of 64 numbers, they typically are around 8, the root of 64. But a score that's larger by 8 means a share that's nearly 3,000 times as large. One word takes everything, and the others get no slope at all.

So all scores are divided by the root of the size $d$:

<play-sharp />

And that's all of it. In a single line:

$$
\text{softmax}\!\left(\frac{Q\,K^T}{\sqrt{d}}\right) V
$$

$Q$, $K$ and $V$ have a row for each word. The small $T$ means that rows become columns, so that each question meets each label.

## Why it doesn't forget

In the memory, the slope was multiplied again at each step back. From 100 steps, 0.0000000073 of it was left. Here it goes back to every word in one single step. It only has to be shared among them:

```text
steps back   slope that arrives   networks that learn it   batches
         5               0.1582              10 of 10                59
        20               0.0451              10 of 10                82
       100               0.0094              10 of 10               195
```

Twenty times as far, and the slope is about a seventeenth. That's a big difference to a hundred millionth.

It isn't free, though. Each word looks at each one before it. In a text of 100 words, those are 5,050 pairs. In one of 1,000, they're 500,500, about a hundred times as many. A memory would only need ten times as many steps. That's why long texts are expensive for language models.

::: tip Try it
In the second figure, go through the words of a text one by one. What does a word in the middle look at, long before the question comes? Nobody ever told it what to do there.
:::

## In the project

The graph gets two new operations. `turn` makes columns out of rows. And `soft` is the softmax for each row, with the mask built in:

<<< @/code/projects/ai/steps/30-one-attention-head/src/graph.zig#soft

For the way back, there's one thought. The shares always add up to 1. So if one grows, the others have to shrink. Only what's above the average slope counts:

<<< @/code/projects/ai/steps/30-one-attention-head/src/graph.zig#soft-back

With these, the head itself is short:

<<< @/code/projects/ai/steps/30-one-attention-head/src/attention.zig#head

`Finder` puts a vector for each word in front of it, and scores behind it:

<<< @/code/projects/ai/steps/30-one-attention-head/src/attention.zig#finder

```sh
zig build run -Doptimize=ReleaseFast            # the table, in about 20 seconds
zig build run -- ask                            # a question that turns
zig build run -- look                           # a trained head reads a text
zig build run -- sharp                          # longer and longer arrows
zig build run -Doptimize=ReleaseFast -- learn   # 5, 20 and 100 steps back, learning side by side
```

The most important test changes a later word. Everything before it has to stay exactly the same:

<<< @/code/projects/ai/steps/30-one-attention-head/src/attention.zig#test

`attention.zig` is new in this step. `graph.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/30-one-attention-head`.

::: code-group
<<< @/code/projects/ai/steps/30-one-attention-head/src/attention.zig [attention.zig]
<<< @/code/projects/ai/steps/30-one-attention-head/src/graph.zig [graph.zig]
<<< @/code/projects/ai/steps/30-one-attention-head/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/attention/30-one-attention-head) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
