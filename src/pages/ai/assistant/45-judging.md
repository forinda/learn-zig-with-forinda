---
title: "Judging answers"
description: "Every step since fine-tuning leaned on one measurement: did the answer contain the thing asked for? Here is what that measurement misses, and what it takes to build a judge you have actually checked."
group: "Assistant"
order: 5
step: 45-judging
---

# Judging answers

Four steps have now been scored the same way: was the thing that was asked for in the answer? It is a good
measurement, because nobody can argue with it.

It is also a poor one, because this answer passes:

```text
cat cat cat cat cat cat cat cat cat cat cat cat cat cat cat cat.
```

So this step writes down what a good answer is, scores a fixed set by hand against that, and then asks each
automatic judge how often it agrees. **A judge nobody has checked is not a measurement; it is a hope.**

## The guide, written first

Three scores, decided before any answer was looked at:

- **good** — the thing asked for is in the answer, something happens to it, and the text reads as English throughout.
- **ok** — the thing is there and the text is English, but one of them is weak: a broken word or two, or the thing named once and never used.
- **bad** — the thing is absent, or the text is not English, or the answer is a list of the same word.

Then 24 answers to six instructions: 7 good, 8 ok, 9 bad. Each carries the reason for its score in the source,
because a score with no reason cannot be argued with later — and the point of writing them down is that somebody,
including me in a month, can disagree with a specific sentence.

The set is built to contain both ways of cheating a judge:

```text
  [bad ] a cat: Once upon a time there was a clever little dog named Max. Max loved
         to run and play with his friends in the park.
         because a good story about the wrong animal: it was not what was asked for

  [bad ] a ball: It was a sunny day and everyone was happy. They played together all
         afternoon and then went home for tea.
         because fluent, pleasant, and never mentions a ball
```

## Two judges, each blind in one direction

The **rule** asks whether the thing is there. The **model** asks how surprised it is by the text — a low loss means
it looks like the text the model was trained on, which stands in for "is this English". Neither knows the other's
half.

<play-twohalves />

Press each button. The rule can only cut left from right, so the repetition answers sit on its good side and defeat
it. The model can only cut top from bottom, so fluent paragraphs about the wrong thing sit on its good side and
defeat it. Each judge fails exactly on the answers that are wrong only in the direction it cannot see.

The sharpest case is the dog:

```text
  mine bad  rule bad  model good  loss 1.52
  Once upon a time there was a clever little dog named Max...
```

That is the **lowest loss of all 24 answers**, and it is a bad answer. The model is not judging quality; it is
judging how much the text resembles TinyStories. Those two things are unrelated whenever the question is whether
the instruction was followed.

## The first thresholds were wrong

The model judge needs two numbers: below which loss is an answer good, and below which is it ok. I set them from
the model's held-out loss on long text, 2.62 — good under 3.0, ok under 4.2 — and the judge came out *useless*:

| | agrees | kappa |
|---|---|---|
| the model alone, first thresholds | 33.3% | **−0.019** |

Kappa is agreement above what chance would give. Zero means no better than guessing, and −0.019 is zero. The
mistake was the number I started from: a short answer scores worse than a long one whatever its quality, so almost
everything fell into "bad".

::: tip Why kappa, and not just the percentage
Nine of the 24 answers are bad. A judge that answered "bad" every single time would agree with me 37.5% of the
time while knowing nothing at all. Kappa takes that out, and a test asserts it: a judge that always picks the
commonest score scores 0.75 on agreement and 0.000 on kappa.
:::

## Tuned, and then tuned honestly

With the thresholds fitted to the hand-scored set — 4.30 and 6.35 — everything changes:

| judge | agrees | kappa |
|---|---|---|
| the rule alone | 54.2% | 0.312 |
| the model alone | 58.3% | 0.394 |
| **both together** | **83.3%** | **0.742** |

The model judge now beats the rule, and the two together beat either. But those thresholds were chosen *knowing
every answer*, which is the oldest way to flatter a measurement. Nobody judging a new answer has that.

So: leave one answer out, pick the thresholds using only the other 23, and score the held-out one with thresholds
that have never seen it. Repeat 24 times.

| judge | tuned on the set | leaving each one out |
|---|---|---|
| the model alone | 0.394 | **0.265** |
| both together | 0.742 | **0.609** |

The gap is the overfitting tax: **0.742 against 0.609**, and the honest number is the one to quote. Both together
still agree with me on 75% of answers at kappa 0.609, which is a real judge — far better than the rule's 0.312, and
built out of two parts that are each nearly useless alone.

## What this is worth, and what it isn't

The honest reading: a rule that checks obedience, plus a model that checks fluency, makes a usable judge for this
narrow task. That is a genuine result and the two-sided figure explains why it works.

Three things it does not show, which matter before anyone reuses the number:

- **24 answers is very few.** Kappa 0.609 on 24 items has a wide interval around it. The leave-one-out number is
  honest about thresholds, not about sample size.
- **I wrote the answers and I wrote the scores.** The good ones are in my English, not TinyStories', which is part
  of why the model found several of them surprising — three answers I called good score worse than 3.8. A second
  person scoring the same 24 would be the next real check, and this step does not have one.
- **The judge only judges this task.** It works because "did it mention a cat" is checkable by rule. Nothing here
  transfers to judging whether an answer is *helpful*, which is the thing real judges are asked for and the reason
  they are so hard to trust.

## In the project

```sh
zig build run -Doptimize=ReleaseFast -- guide     # the 24 answers and why each got its score
zig build run -Doptimize=ReleaseFast -- judges    # the three judges against my scores
zig build run -Doptimize=ReleaseFast -- best      # tuned, and then leaving each one out
```

::: code-group
<<< @/code/projects/ai/steps/45-judging/src/judge.zig [judge.zig]
<<< @/code/projects/ai/steps/45-judging/src/main.zig [main.zig]
:::

Stage 9 ends here. [What the training taught](/ai/assistant/notes) puts the findings from the whole run in one
place: the ten hours of training, the four ways of making the model an assistant, and the measurement mistakes
that each took a day to find.

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/assistant/45-judging) Quizzes on what you just read, a snippet to predict,
a bug to fix, and this step to build yourself.
:::
