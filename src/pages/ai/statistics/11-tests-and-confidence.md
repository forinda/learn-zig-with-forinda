---
title: "Tests and confidence"
description: "Is 92% really better than 90%, or just luck? Intervals from drawing the test set again and again, comparing two models fairly, and why the best of many always looks too good."
group: "Statistics"
order: 4
step: 11-tests-and-confidence
---

# Tests and confidence

You've built a new spam filter. On 500 mails it's right in 92% of all cases, and the old one in 90%. So the new one is better. Or is it?

With 500 other mails, both numbers would be a little different. Perhaps the old one would be ahead. This question comes up each time you change a model, and most people skip it. In this step you'll learn to answer it.

## Draw it again

What you'd really need is many test sets. Then you'd see how much the 92% go up and down. But you've got only one.

So use a trick. Your 500 mails are the best picture of all mails that you have. So pretend that they **are** all mails, and draw new test sets from them: take one at random, put it back, and take the next one, 500 times. Some mails come up twice or three times, others not at all. For each of these sets, work out the share of right answers. And do this 10,000 times.

<play-redraw />

Now you see how much the result goes up and down by chance. Put the 10,000 results in order, and cut off 2.5% at each end. What's left is the **95% interval**:

```text
500 mails        measured     95% interval
the new one         92.0%   89.6% to 94.2%
the old one         90.0%   87.2% to 92.6%
```

This is called the **bootstrap**. It's named after the saying about pulling yourself up by your own bootstraps. It looks like cheating, but it works, and for nearly everything: for a mean, a median, or any score you can think of. All you need is a loop.

For shares there's also a formula, from [the square root of n](/ai/statistics/08-random-samples#how-fast). For the share $p$ of $n$ answers:

$$
p \pm 1.96 \sqrt{\frac{p(1 - p)}{n}}
$$

With 0.92 and 500, that's 92% ± 2.4%. It's the same interval.

## What do the 95% mean?

It's easy to get this wrong. It doesn't mean that 95% of all mails do something. It says something about the **method**: if you make such intervals again and again, about 95 of 100 hold the true value.

You can check that, with a model whose truth you know:

<play-cover />

I did the same with 3000 test sets and the functions of this step, for a filter that's right in 90% of all cases. With 200 mails, 95.8% of the intervals held the truth, and with 1000 mails 95.1%. So the method keeps its promise. But 5 in 100 miss, and nobody tells you which ones.

### When all answers are right

The bootstrap has a weak spot. The filter from [Bayes' rule](/ai/statistics/09-bayes-rule#does-it-work) had 20 of 20 right. However often you draw them again, it's always 20 of 20, so the interval goes from 100% to 100%. That's nonsense.

Ask the other way round: how bad could the filter be, and still get 20 right in a row with a chance of 5%?

$$
p^{20} = 0.05 \quad \Rightarrow \quad p = 0.861
$$

So anything from 86% up would fit. That's all that 20 out of 20 tells you. It sounded like more.

## Is one really better?

Look at the two intervals again: 89.6% to 94.2%, and 87.2% to 92.6%. They overlap a lot. But that isn't the right way to compare. Both filters got **the same** mails. Hard mails are hard for both, and that makes both numbers go up and down together.

So compare them mail by mail:

|  | old one right | old one wrong |
|---|---|---|
| **new one right** | 440 | 20 |
| **new one wrong** | 10 | 30 |

440 mails were right for both, and 30 wrong for both. They say nothing about who's better. What counts are the 30 mails where they differ. There it's 20 to 10.

For each mail, write 1 if only the new one is right, −1 if only the old one is, and 0 otherwise. The mean of that is the lead, 2%. Draw it again 10,000 times, and you get an interval for it: **−0.2% to 4.2%**. The 0 is in there. So it may well be that the new one isn't better at all.

### Luck alone

There's a second way to ask, and it's the older one. Suppose both are equally good. Then for each of the 30 mails, it was pure chance who got it right. So throw a coin for each one, and see how far apart they end up. How often is it 10 or more?

<play-luck />

In 9.5% of all cases. This number is called the **p-value**: how often luck alone gets you at least that far. If it's small, luck is a bad explanation. Usually people draw the line at 5%, but that's only a habit.

The p-value is **not** the chance that both are equally good. That's the mistake from Bayes' rule again: how probable the data is if it was luck, and how probable luck is, given the data, are two different questions.

And 9.5% doesn't mean that the new one is no better. It means that you **don't know yet**. With ten times as many mails and the same shares, the picture is clear: the difference is 1.3% to 2.7%.

## The best of many

Now the trap that almost everybody falls into. You try 20 different settings, test them all on the same 500 mails, and keep the best one. It has 92.3%. Great?

<play-tries />

All the models in this figure are **equally good**. Each one is right in 90% of all cases. One of them is always the luckiest, and that's the one you pick:

```text
filters tried    the best one seems to have
            1                         90.0%
            5                         91.5%
           20                         92.3%
          100                         93.2%
```

So the more you try, the better your best result looks, without anything being better. Whoever chooses with a test set has used it up. You need a **fresh** one for the final number. That's why data is split into three parts, and you'll do that in the next stage.

You can use these three questions for every result you see from now on:

1. On how many examples was it measured, and what's the interval?
2. Were both measured on the same examples, and compared one by one?
3. How many others were tried before this one?

::: tip Try it
A model is right in 45 of 50 cases. Work out the interval with the formula. A colleague's model has 47 of 50. What do you say?
:::

## In the project

The bootstrap is two short functions, and the middle 95% is a sorted list with its ends cut off:

<<< @/code/projects/ai/steps/11-tests-and-confidence/src/confidence.zig#interval

<<< @/code/projects/ai/steps/11-tests-and-confidence/src/confidence.zig#bootstrap

`luck` turns each difference round, or doesn't:

<<< @/code/projects/ai/steps/11-tests-and-confidence/src/confidence.zig#luck

```sh
zig build run -- again   # draw 50 answers again and again
zig build run -- cover   # 48 test sets, and which intervals hold the truth
zig build run -- luck    # the lead of 10, by the throw of a coin
zig build run -- tries   # 48 equally good filters, and the best so far
```

<<< @/code/projects/ai/steps/11-tests-and-confidence/src/main.zig#cover

The most important test checks the promise itself: 400 test sets with a known truth, and about 95% of the intervals have to hold it:

<<< @/code/projects/ai/steps/11-tests-and-confidence/src/confidence.zig#test

`confidence.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/11-tests-and-confidence`.

::: code-group
<<< @/code/projects/ai/steps/11-tests-and-confidence/src/confidence.zig [confidence.zig]
<<< @/code/projects/ai/steps/11-tests-and-confidence/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/statistics/11-tests-and-confidence) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
