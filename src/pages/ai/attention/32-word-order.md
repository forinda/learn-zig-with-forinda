---
title: "Word order"
description: "Attention alone can't tell \"dog bites man\" from \"man bites dog\". Give each place a mark, or turn the arrows, and it knows who bites."
group: "Attention"
order: 3
step: 32-word-order
---

# Word order

"Dog bites man." "Man bites dog." The same three words. One is an ordinary day, and the other one is in the newspaper.

Your attention heads can't tell them apart. Look at how a head works: it compares its question with each label, turns the results into shares, and adds up the values. Nowhere does it say **where** a word stands. And with a sum, the order makes no difference. To attention, a text is a bag of words.

<play-shuffle />

The memory in [step 28](/ai/words/28-a-memory) didn't have this problem. It read one word after another, so the order was built in. That's the price for looking at all words at once: now you have to tell the network the order yourself.

Here's a simple test for that. At each word, the network should say which one stood **three places before**. The words are random, so there's nothing to guess.

## A vector for each place

The first idea: number the places. Each word already has a vector. So give each **place** one too, and add the two. "dog" at place 0 is then something other than "dog" at place 2. The numbers in these vectors are weights like all others, and the network learns them.

That works. With texts of 24 words, it gets 100% right. But now give it one with 48 words. From place 24 on, there are vectors that it has never used. They're still as random as at the start.

## Turn the arrows

"Three places before" has nothing to do with place 17 or 170. Only the **distance** counts. Is there a mark where the distance is built in?

There is, and you know it from computer graphics. Take the numbers of a question in pairs. Each pair is an arrow in the plane. Now [turn it](/maths/transforms/13-move-scale-turn), and further for each place. Do the same with the labels.

By hand, with 10° for each place:

- question at place 7: turned by 70°. Label at place 4: by 40°. That's 30° between them.
- question at place 107: by 1,070°. Label at place 104: by 1,040°. Again 30°!

How well two arrows fit depends only on the angle between them. So the same distance always gives the same result, wherever in the text it is.

<play-clocks />

This is called **rotary position embedding**, or RoPE. Most of today's large language models do it like this. There isn't a single weight to learn.

## Fast and slow hands

Why do the pairs turn at different speeds? A clock has several hands for the same reason. A single fast arrow comes around to the same spot again and again. It can't tell 3 places from 9, just as a second hand can't tell you the hour. A slow one can, but it hardly notices a difference of one.

Together they do both:

<play-peak />

The first pair turns by 57° at each place, which is one radian. With eight pairs, each one turns at 0.56 times the speed of the one before.

The slow ones have a price: for them, 3 and 4 places back look nearly alike. But a head can learn how much each pair counts, by making its numbers larger or smaller.

## Longer than ever before

Eight networks for each way. They all learned with texts of 24 words, and then they got longer ones:

```text
which word stood three places before?
places     24 words, as in training   48 words   96 words
none                            30%        25%        22%
learned                        100%        54%        34%
turned                         100%       100%        92%
```

Guessing gives 12.5%. Without marks, it gets a bit more than that, since it at least knows which words there are.

With learned vectors, the first half of a text of 48 words works, and the second half doesn't. With turned arrows, nothing changes at double the length. At four times the length, it's a bit less. There are more words then whose arrows happen to lie nearly right, and each of them takes away a small share.

::: tip Try it
In the last figure, take 2 pairs. Which distances far away fit nearly as well? Then add one pair after another. When do they disappear, and what happens to the direct neighbours?
:::

## In the project

The graph gets the operation `spin`. On the way back, the slopes have to be turned as well, but in the other direction:

<<< @/code/projects/ai/steps/32-word-order/src/graph.zig#spin

`look` is the head from [step 30](/ai/attention/30-one-attention-head), except that questions and labels may be turned first. The values stay as they are, since they aren't compared with anything:

<<< @/code/projects/ai/steps/32-word-order/src/places.zig#places

And `Echo` is the test with the word three places before:

<<< @/code/projects/ai/steps/32-word-order/src/places.zig#echo

```sh
zig build run -Doptimize=ReleaseFast   # the table, in about 5 seconds
zig build run -- shuffle               # dog bites man, in all orders
zig build run -- turn                  # question and label as arrows
zig build run -- peak                  # more and more pairs
zig build run -- learn                 # all three ways learn side by side
```

The tests say in code what this page says in words. Without marks, the order makes no difference. After turning, only the distance counts. And only one of the two ways works in longer texts:

<<< @/code/projects/ai/steps/32-word-order/src/places.zig#test

`places.zig` is new in this step. `graph.zig` and `main.zig` changed, and in `attention.zig` the second half of `look` is now a function of its own, `weigh`. The other files are the same as before. All of them are in `code/projects/ai/steps/32-word-order`.

::: code-group
<<< @/code/projects/ai/steps/32-word-order/src/places.zig [places.zig]
<<< @/code/projects/ai/steps/32-word-order/src/graph.zig [graph.zig]
<<< @/code/projects/ai/steps/32-word-order/src/attention.zig [attention.zig]
<<< @/code/projects/ai/steps/32-word-order/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/attention/32-word-order) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
