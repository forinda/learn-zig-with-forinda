---
title: "Many heads"
description: "Several small attention heads side by side, each with a question of its own. Switch one off, and see what the network no longer knows."
group: "Attention"
order: 2
step: 31-many-heads
---

# Many heads

Read this, and guess what comes next: "every road will ride …"

You need to know several things at once. The last word is "ride". But is it a noun, as in "a ride", or something you do? Look back for a "will". Has there been a verb already? Look again. Is there an adjective? Once more.

One [attention head](/ai/attention/30-one-attention-head) has only one question for each word. And its shares always add up to 1. If it wants to look at three words, each gets only a part, and everything it finds is stirred together.

So give it several heads. Each has its own question, its own labels and its own values.

## Not more, only smaller

That sounds expensive, but it isn't. A word here is 16 numbers. Instead of one head that works with 16, you take four that work with 4 each. Side by side, their results are 16 numbers again:

<play-parting />

At the end, one more grid of weights mixes the results. Otherwise each head would only ever reach its own quarter of the numbers. By hand, for four heads:

- questions, labels and values: 4 heads, 3 grids each, each with $16 \cdot 4 = 64$ weights, so 768
- to mix: $16 \cdot 16 = 256$ weights
- together 1,024, and that's the same for one, two or eight heads

There's one more small change. Up to now, only what the head found went on. Now the word itself does too, and what was found is added to it. Without that, the network could forget which word it's at. You know this from [Residual connections](/ai/deeper-networks/21-residual-connections).

## Does it help?

Back to the sentences from [A memory](/ai/words/28-a-memory). Eight networks for each number of heads, all with exactly as many weights:

```text
heads   loss after 100 batches   after 600   wrong sentences
    1                    1.553       1.428        51 of 1000
    2                    1.519       1.421        16 of 1000
    4                    1.483       1.421        15 of 1000
    8                    1.488       1.422        14 of 1000
the best possible: 1.414
```

Yes. With several heads, it learns faster, and it writes only a third as many wrong sentences. But look closely: from two heads on, there's hardly any difference. This grammar is small, and there isn't that much to look for. So don't believe that more is always better. Measure it.

## Who looks where?

Nobody tells the heads what to look for. Each starts with random weights. Let's see what has become of the four heads of one network:

<play-heads />

After "the fast rider can climb near every", heads 1 and 4 look at "fast", with 93% and 88%. So there's been an adjective, and now a noun has to come. Without "fast" in the sentence, head 4 looks at "can" instead. For the last word in "every road will ride", head 3 gives 98% to "will".

It's tempting to give them names: "the adjective head", "the verb head". But be careful! A share tells you where a head looks. It doesn't tell you what the network does with it.

## Switch one off

If you want to know what something is good for, take it away. That's an experiment, and it's worth more than a nice picture:

<play-mute />

"the rider sees the tired bunch" is a complete sentence, and the network is 100% sure that it ends here. Without head 4, it's only 3%. Suddenly it expects a verb. Head 4 had looked at "sees", with 95%. Without it, the network doesn't know that there's been a verb.

Without head 3, "every road will ride" gets into trouble. "near" or "with" should come next, with 100%. Only 18% are left, since "ride" now looks like a noun.

And head 2? It looks at the start 96% of the time after "every". If you switch it off there, hardly anything happens. That happens in large models too. Many heads can be removed, and you hardly notice.

::: tip Try it
Find out in the last figure what head 1 is good for. Is there a sentence where it's really needed? And for which sentence is it all the same which head you switch off?
:::

## In the project

The graph gets one operation, `join`. It puts the rows of two grids side by side:

<<< @/code/projects/ai/steps/31-many-heads/src/graph.zig#join

`Heads` uses `Head` from the last step just as it is, several times:

<<< @/code/projects/ai/steps/31-many-heads/src/heads.zig#heads

`Guesser` is the whole network:

<<< @/code/projects/ai/steps/31-many-heads/src/heads.zig#guesser

Training and judging have a file of their own now, since you'll need them for each network from here on. Each sentence gives a guess for every word, all at once:

<<< @/code/projects/ai/steps/31-many-heads/src/sentences.zig#batch

```sh
zig build run -Doptimize=ReleaseFast   # the table, four threads, in about 15 seconds
zig build run -- look                  # four heads read a sentence
zig build run -- learn                 # one head and four heads learn side by side
zig build run -- write                 # it writes and writes
```

`learn` shows only one network of each kind. A single pair can turn out either way, and that's why the table has eight of them.

One head has to give the same as in the last step, and all slopes are compared with measured ones:

<<< @/code/projects/ai/steps/31-many-heads/src/heads.zig#test

`heads.zig` and `sentences.zig` are new in this step. `graph.zig` and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/31-many-heads`.

::: code-group
<<< @/code/projects/ai/steps/31-many-heads/src/heads.zig [heads.zig]
<<< @/code/projects/ai/steps/31-many-heads/src/sentences.zig [sentences.zig]
<<< @/code/projects/ai/steps/31-many-heads/src/graph.zig [graph.zig]
<<< @/code/projects/ai/steps/31-many-heads/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/attention/31-many-heads) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
