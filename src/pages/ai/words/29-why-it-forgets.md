---
title: "Why it forgets"
description: "Slopes get multiplied again at every step back, so they fade or explode. See how far a network can remember, and stop the explosions with clipping."
group: "Words"
order: 3
step: 29-why-it-forgets
---

# Why it forgets

"I grew up in Kenya. Then I moved around a lot, worked in five countries, and met my best friends on the way. But the language I dream in is still …"

You know what could come next, because you remember a word from far back. Can your network do that too?

Let's give it the simplest test there is. It sees one of four words. Then come words that say nothing. At the end, it's asked: which one was the first? There's nothing to understand here, only to remember. I trained ten new networks for each distance, with 1,000 batches at most:

| Steps back | Networks that learn it |
|---|---|
| 5 | 10 of 10 |
| 10 | 8 of 10 |
| 20 | 5 of 10 |
| 50 | 1 of 10 |
| 100 | 0 of 10 |

At 100 steps they simply guess, and get a quarter right. Their memory has 16 numbers. That's plenty for one of four words. So room isn't the problem. They never **learn** that they should keep it.

## The same number, again and again

To learn that, the slope has to get from the last word back to the first. And at every step it's multiplied by the memory's weights. They're always the same ones!

Take a memory of a single number again, with the weight 0.9. After one step back, 0.9 of the slope is left. After two, it's $0.9 \cdot 0.9 = 0.81$. After twenty, it's 0.12, and after a hundred, 0.00003. With 1.1, it's the other way around: after a hundred steps, it's 13,781 times as large.

<play-powers />

Only at exactly 1 does it stay the same. You've seen slopes that don't get through before, in [Residual connections](/ai/deeper-networks/21-residual-connections). There, each layer had weights of its own, some a bit larger, some smaller. Here, it's the same grid at every step.

And there's the tanh. The slope is also multiplied by its slope, and that's 1 at most, and nearly 0 when the memory is close to 1 or -1. So usually it fades. Here's a new network with 16 numbers, before it has learned anything:

<play-forget />

This is called **vanishing gradients**, and the other direction **exploding gradients**. In the test from above, the networks also start with a slope that fades. This much of it is typically left at the first word:

| Steps back | What's left of 1 |
|---|---|
| 5 | 0.3 |
| 20 | 0.023 |
| 50 | 0.000059 |
| 100 | 0.0000000073 |

The first word does get a slope. But it's so tiny that it drowns in what the words shortly before the end have to say.

## The cliff

When slopes explode, something else goes wrong. Picture yourself walking down into a valley, and the slope tells you how long your next step is. That works well, until you stand at a cliff. The slope is huge there. So you take one gigantic step, and land somewhere far behind the mountains.

The remedy is nearly too simple. If the slope is longer than a limit, make it shorter, up to that limit. You still walk in the same direction, only not that far. It's called **clipping**:

<play-cliff />

Without a limit, a single step takes the weight from 1.25 to −17.68. With a limit of 5 or 20, it arrives at 1. With 100, it jumps over the bottom, lands on the flat side, and creeps along from there.

Does it help real networks? Here they start with weights 1.5 times as large, take plain steps, and have to look 10 steps back:

```text
plain steps, large weights, 10 steps back
without clipping  2 of 10 learn it
with clipping     10 of 10 learn it
```

There's one thing to watch out for: all slopes have to be made shorter **together**, by the same factor. If you cut each one by itself, you walk in a different direction. By hand: the slopes 3 and −4 have the length $\sqrt{3^2 + 4^2} = 5$. With a limit of 1, both are divided by 5: 0.6 and −0.8.

## What clipping can't do

Try the left side of the last figure. It's nearly flat, and no limit helps there. You can shorten a slope that's too long. But if nothing arrives, there's nothing left to make longer. You'd only make the noise louder.

So people have built memories that keep things better. The best known is the **LSTM**, from 1997. It adds to its memory rather than overwriting all of it each time, and it learns when to keep something and when to forget it. That's the same trick as with residual connections: a way back on which the slope isn't multiplied each time. With it, networks remember much longer.

But everything still has to go through that one small memory, word by word. What if the last word could simply **look back** at all the others? Then the first word would be one step away, and not a hundred. That's attention, and it's the next stage.

::: tip Try it
In the second figure, take weights × 1.5 and go through the networks. Some of them keep their slope quite well. What happens with × 0.5, and does any network escape it?
:::

## In the project

A slope through a memory of one number is only a loop:

<<< @/code/projects/ai/steps/29-why-it-forgets/src/recall.zig#single

`clip` first adds up all the slopes, in every grid. Only then does it know how long they are together:

<<< @/code/projects/ai/steps/29-why-it-forgets/src/recall.zig#clip

The test with the first word:

<<< @/code/projects/ai/steps/29-why-it-forgets/src/recall.zig#task

`Recall` uses the network from the last step as it is. New is only that it guesses once, at the end, and that its slopes are clipped:

<<< @/code/projects/ai/steps/29-why-it-forgets/src/recall.zig#recall

And the cliff from the figure:

<<< @/code/projects/ai/steps/29-why-it-forgets/src/recall.zig#cliff

```sh
zig build run -Doptimize=ReleaseFast             # both tables, in about 20 seconds
zig build run -- fade                            # one number, again and again
zig build run -- back                            # the slope in new networks
zig build run -- cliff                           # with a limit, and without
zig build run -Doptimize=ReleaseFast -- recall   # 5, 20 and 100 steps back, learning side by side
```

The tests check that clipping keeps the direction, that a slope below the limit stays as it is, and that a network really learns to look back three steps:

<<< @/code/projects/ai/steps/29-why-it-forgets/src/recall.zig#test

`recall.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/29-why-it-forgets`.

::: code-group
<<< @/code/projects/ai/steps/29-why-it-forgets/src/recall.zig [recall.zig]
<<< @/code/projects/ai/steps/29-why-it-forgets/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/words/29-why-it-forgets) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
