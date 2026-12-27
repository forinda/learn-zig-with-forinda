---
title: "Preferences"
description: "Show the model a better answer and a worse one and make the better one likelier. The method works — and on a model this small, every point of preference is paid for out of its ability to write."
group: "Assistant"
order: 3
step: 43-preferences
---

# Preferences

[Fine-tuning](/ai/assistant/41-fine-tuning) needs a good answer to exist. Someone has to write one.

A preference needs less: not a good answer, only that one of two answers is better. That is a far easier thing to
collect — it is what people are actually good at — and it is how real assistants are trained.

This step builds it, checks it, and then reports what it cost, which on a model of 509,888 weights is more than it
bought.

## Pairs you can check

Same trick as step 41: make the data out of TinyStories so nobody has to judge anything. Asked for a story about a
cat, a story with a cat in it is the better answer, and a story with a dog in it is the worse one.

```text
  the instruction, shared by both answers:
    Tell me about a cat.

  the better answer:
    Once upon a time, there was a little white cat named Fluffy. Fluffy loved to play with
    her best friend, a small boy named Timmy.

  the worse answer:
    Once upon a time, there was a clever little dog named Max. Max loved to run and play
    with his friends in the park.
```

The worse answer is a perfectly good story. It is worse in exactly one way: it is not what was asked for. That
keeps the measurement about the method rather than about anyone's taste.

16,999 pairs, a tenth held back. And a number worth having before starting: asked which of a held-back pair it
prefers, the model gets it right **45% of the time**. A coin gets 50. Writing stories well teaches a model nothing
about doing what it was told.

## The loss

For each pair, DPO asks one question: *has the better answer gained on the worse one, compared with the model we
started from?*

That comparison needs a frozen copy of the starting model, and the amount is `beta`. Written out, the loss is
`-log σ(z)`, which is `log(1 + e^-z)`:

<<< @/code/projects/ai/steps/43-preferences/src/prefer.zig#loss

The property to test is what happens when the two models agree. Then `z` is 0, and `-log σ(0)` is **log 2**:

```zig
try std.testing.expectApproxEqAbs(@log(2.0), graph.at(loss).values[0], 1e-12);
```

The run prints it too. Step 0 of every run below reads `0.6931`, because at step 0 the model being trained *is*
the frozen one. Two more tests check the slopes go the right way, and by the same amount: the better answer's loss
is pushed down exactly as hard as the worse answer's is pushed up.

::: tip Preferences come after fine-tuning
Every run here starts from step 41's `tuned.net`, not from the base model. A preference refines a model that
already answers instructions; it is not a cheaper way to teach it to answer them in the first place.
:::

## It works, and here is the bill

Four runs, 400 steps each, same pairs, same beta, only the learning rate changed:

<play-paidfor />

| rate | prefers the better answer | loss on plain stories |
|---|---|---|
| *(start)* | 42.0% | 2.5806 |
| 3e-5 | 42.5% | 2.6052 |
| 1e-4 | 47.0% | 2.8357 |
| 3e-4 | 53.5% | 3.6782 |
| 1e-3 | **64.0%** | **15.5883** |

Read the two columns together, because either one alone tells a lie. The preference goes up at every rate — the
method works, and the mechanism is doing what it was built to do. And the model's ordinary writing gets worse at
every rate, faster than the preference improves.

At 1e-3 the model prefers the better answer 64% of the time and **cannot write a sentence**:

```text
Once upon a time!ked! C!!!!!"!!!!!! You!!" it,!!!her!ked!!!!! This!ked!! John!!!ked!!
```

Asked for each of the eighteen things fifty times, that model produced the thing asked for in **0 of 900** stories.
The base model manages 8.9% and step 41's fine-tune 15.2%.

## Why the gauge can rise while the model falls

Preferring the better answer is a comparison between **two answers you are given**. The model never has to produce
anything. It only has to score one text above another, and it can do that while assigning almost no probability to
every text — as long as the worse one gets even less.

So "prefers the better answer" is a proxy. Optimising it hard gets you a model that is excellent at the proxy and
useless at the job. That is the whole failure, and it is visible only because the loss on plain stories was
measured alongside.

::: warning The first version of this step did not measure that
It reported 72.5% on preferences and called it a success. The model behind that number writes the line above.
Step 41 measured plain-story loss beside the instruction loss for exactly this reason, and dropping it here is
what let a broken run look like a good one. The program now prints the story loss every hundred steps and says so
outright when the model comes apart.
:::

A `beta` of 0.1 is what holds the model to the one it started as, so the obvious response is to raise it. It does
not buy a way out:

| rate | beta | prefers | plain stories |
|---|---|---|---|
| 1e-4 | 0.5 | 44.0% | 2.6620 |
| 3e-4 | 0.5 | 49.0% | 3.0909 |
| 1e-3 | 0.5 | 72.5% | model destroyed |
| 1e-3 | 1.0 | 50.5% | 12.8389 |

Every one of the seven runs sits on the same trade. **There was no setting at which the preference rose and the
writing held still.**

## What this does and does not show

It shows the method implemented and checked: `log 2` at the start, slopes that balance, a preference that moves the
right way at every rate.

It does not show DPO failing. It shows **this model** being too small to pay for it. 509,888 weights is barely
enough to write TinyStories at all; there is no slack to spend on preferring one story to another, so the
preference comes straight out of the writing. The research plan said this would happen at exactly this point —
*from here on, use an open pretrained model beside your own* — and these are the numbers behind that sentence.

The honest conclusion is the uncomfortable one: on this model, preference training is not worth running. Knowing
that, and being able to show the curve, is the result.

## In the project

```sh
zig build run -Doptimize=ReleaseFast -- choosing          # the pairs, and the model's starting score
zig build run -Doptimize=ReleaseFast -- teach 400 1e-4 0.1  # steps, rate, beta
zig build run -Doptimize=ReleaseFast -- obey              # what each model actually writes
```

`prefer.zig` is new, and `graph.zig` gained one node, `softly`, which is `log(1 + e^x)` worked out so a large `x`
does not overflow.

::: code-group
<<< @/code/projects/ai/steps/43-preferences/src/prefer.zig [prefer.zig]
<<< @/code/projects/ai/steps/43-preferences/src/graph.zig [graph.zig]
<<< @/code/projects/ai/steps/43-preferences/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/assistant/43-preferences) Quizzes on what you just read, a snippet to
predict, a bug to fix, and this step to build yourself.
:::
