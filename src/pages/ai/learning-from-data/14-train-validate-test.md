---
title: "Train, validate, test"
description: "Why you never ask a model about what it already knows: three parts of the data, choosing between models, taking turns, and rows that sneak from one part to another."
group: "Learning from data"
order: 3
step: 14-train-validate-test
---

# Train, validate, test

A student gets 100 exercises with all the answers, learns them by heart, and then writes a test with the very same 100. The result is perfect. What does it say about the student? Nothing.

With models, it's the same. This page is short on maths. But it's the one that most wrong claims about AI come from, so take your time.

## A model that only remembers

Here's a model that learns nothing at all. It just keeps all the rows. If you ask it about a new place, it looks for the closest row it knows, and gives the same answer. You can also ask several rows and let them vote. It's called **nearest neighbours**:

<play-neighbours />

Two half moons, orange and blue. No straight border fits between them, but this model doesn't care.

With one neighbour, it's right on every single point it knows. Of course: the closest point to each of them is the point itself. But the map has little islands around single points that were only there by chance. On other points, it does worse.

## Three parts

So you need rows that the model has never seen. Deal your data out into three parts, **before** you do anything else:

- **Train**: the model learns from these. Most of the rows.
- **Validate**: you choose with these. How many neighbours? Which rate? Which model?
- **Test**: you look at these once, at the very end, and report the result.

<play-split />

Shuffle first. Tables are nearly always sorted in some way: by date, by name, or first all the good ones. If you just cut off the end, the last part can look entirely different.

### Why three, and not two?

The model doesn't see the second part. But **you** do. Here it is with 300 points: 180 to learn, 60 to choose, and 60 to report.

```text
neighbours    on what it learned    on what it's chosen with
         1               100.0%                       90.0%
         3                97.2%                       91.7%
         7                94.4%                       93.3%
        15                92.2%                       91.7%
        31                88.3%                       91.7%
        61                86.7%                       90.0%
       121                78.3%                       85.0%
chosen: 7. On the last part, once: 85.0%
```

The first column would choose 1 neighbour, and that's wrong. The second one chooses 7, with 93.3%. But on the last part, those 7 only reach 85%.

Why? You've met it in [Tests and confidence](/ai/statistics/11-tests-and-confidence): if you try many and take the best, you also take the luckiest. The 93.3% helped to choose, so it's no longer a fair result. Only the last part is. And with just 60 points, luck plays a part there too: from 85%, the truth can be anywhere from about 76% to 94%.

So the rule is: **the last part is used once.** If you look at it, change something, and look again, it has become the second part, and you no longer have a third one.

## Taking turns

60 points aren't much to choose with. In the table, 3, 15 and 31 neighbours all have the same 91.7%. If you've got little data, let the parts take turns. Cut the rows into five pieces. Four are for learning, and one gets asked. Then the next one, until each was asked once. That's **cross-validation**:

<play-folds />

```text
neighbours    five turns                             mean
         1     93.8%  93.8%  89.6%  91.7%  89.6%    91.7%
         3     95.8%  93.8%  87.5%  91.7%  91.7%    92.1%
         7     93.8%  95.8%  89.6%  95.8%  91.7%    93.3%
        15     89.6%  93.8%  91.7%  93.8%  89.6%    91.7%
        31     85.4%  91.7%  87.5%  95.8%  89.6%    90.0%
        61     83.3%  87.5%  81.3%  93.8%  87.5%    86.7%
       121     79.2%  79.2%  85.4%  81.3%  81.3%    81.3%
```

Now 240 points have been asked instead of 60, and the numbers fall as you'd expect. You also see how far the single turns are apart: with 7 neighbours, from 89.6% to 95.8%, just because other points were asked.

It costs five times as much work. For small models that's nothing. For a large network that learns for weeks, nobody does it. There you have so much data that one part is enough. The last part stays out of the turns in any case.

## Rows that sneak over

The three parts only help if they really have nothing to do with each other. Suppose the table was pasted together from two lists, and every row is in it twice. You shuffle, deal it out, and everything looks right:

```text
with every row twice, 1 neighbour: 92.5% on the last part, 86.5% on fresh rows
```

Many rows of the last part have their twin in the first. So the model has seen the answers, and one neighbour suddenly looks great. This is called **leakage**, and it happens to professionals too. The usual ways:

- **The same thing twice.** Two photos of one dog, two mails of one conversation. Deal out dogs, not photos.
- **The future.** If you want to predict tomorrow, don't learn from the day after. Data with a date gets cut by date, not shuffled.
- **A column that gives it away.** "Medicine taken" as an input for "is this person ill?".
- **Scaling too early.** Take the mean and the deviation from the first part only, as in [Linear regression](/ai/learning-from-data/12-linear-regression#scaling).

Large language models have the same trouble, on a huge scale. If the questions of a test are somewhere on the internet, the model may have read them, along with the answers. You'll come back to this when we build one.

And if a result is too good to be true, don't celebrate. Look for the leak.

::: tip Try it
In the second figure, press "Don't shuffle". The first part has 29 rows. Then a model that always says yes does well on it. How well does it do on the last part?
:::

## In the project

Shuffling goes from the back: swap each row with any of those that are left. So every order is equally likely. Then two cuts:

<<< @/code/projects/ai/steps/14-train-validate-test/src/split.zig#split

It only deals out row **numbers**. The rows themselves stay where they are.

The neighbours need no learning. But asking them is slow, since every question goes through all the rows:

<<< @/code/projects/ai/steps/14-train-validate-test/src/split.zig#near

And taking turns:

<<< @/code/projects/ai/steps/14-train-validate-test/src/split.zig#turns

```sh
zig build run -- deal    # rows get shuffled and dealt out
zig build run -- near    # the map, with more and more neighbours
zig build run -- turns   # each piece is asked once
```

<<< @/code/projects/ai/steps/14-train-validate-test/src/main.zig#near

The first test is worth having in every project of yours. It counts how often each row turns up in the three parts, and it has to be once:

<<< @/code/projects/ai/steps/14-train-validate-test/src/split.zig#test

`split.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/14-train-validate-test`.

::: code-group
<<< @/code/projects/ai/steps/14-train-validate-test/src/split.zig [split.zig]
<<< @/code/projects/ai/steps/14-train-validate-test/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/learning-from-data/14-train-validate-test) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
