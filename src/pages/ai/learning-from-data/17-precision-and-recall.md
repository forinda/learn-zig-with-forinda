---
title: "Precision and recall"
description: "Why 99% right can be worthless, the four things that can happen, precision and recall, where to draw the line between yes and no, and what a mistake costs."
group: "Learning from data"
order: 6
step: 17-precision-and-recall
---

# Precision and recall

A bank wants to find fraud. One payment in a hundred is a fraud. You build a model, and it's right in 99% of all cases. Are you proud of it?

Here's another model that's right in 99% of all cases:

```zig
fn fraud(_: Payment) bool {
    return false;
}
```

It says "no" to everything. It has never found a single fraud, and never will. But 99 out of 100 payments are good, so it's right 99 times.

If one answer is rare, the share of right answers says next to nothing. That share is called **accuracy**, and most of the things people want to find are rare: illnesses, faults, fraud, earthquakes.

<play-rare />

## Four things can happen

So don't count what's right. Count what happened. There are four cases:

| | it's a fraud | it's good |
| --- | --- | --- |
| **the model says yes** | caught | false alarm |
| **the model says no** | missed | quiet |

This table is called the **confusion matrix**. From it come two questions, and they're not the same:

$$
\text{precision} = \frac{\text{caught}}{\text{caught} + \text{alarms}} \qquad \text{recall} = \frac{\text{caught}}{\text{caught} + \text{missed}}
$$

- **Precision**: if the model says yes, how often is it right? That's what a customer wants to know whose card has just been blocked.
- **Recall**: of all the frauds, how many did it find? That's what the bank wants to know.

"Always no" has a recall of 0%. "Always yes" has a recall of 100%, and with one fraud in a hundred a precision of 1%. So you always need both. A single one is easy to get.

## Where to draw the line

A model doesn't really say yes or no. It gives a probability, as in [Logistic regression](/ai/learning-from-data/13-logistic-regression), and somebody draws a line. Most people take 50% without a second thought. But you may draw it anywhere:

<play-threshold />

Move the line to the left, and you catch more frauds, but also more good people. Move it to the right, and there are fewer false alarms, but more frauds get away. Here are 10,000 payments, 102 of them fraud:

```text
yes above   caught   missed   alarms   accuracy   precision   recall     F1
     0.01       98        4      666      93.3%       12.8%    96.1%   0.23
     0.05       84       18      206      97.8%       29.0%    82.4%   0.43
      0.1       78       24      113      98.6%       40.8%    76.5%   0.53
      0.2       72       30       51      99.2%       58.5%    70.6%   0.64
     0.35       53       49       32      99.2%       62.4%    52.0%   0.57
      0.5       46       56       18      99.3%       71.9%    45.1%   0.55
      0.8       28       74        4      99.2%       87.5%    27.5%   0.42
     0.95       16       86        0      99.1%      100.0%    15.7%   0.27
        1        0      102        0      99.0%        0.0%     0.0%   0.00
```

Look at the accuracy. From 0.2 down to the last line, it's always about 99%, whether the model finds 72 frauds or none at all. The other columns tell you what's really going on.

The last column, **F1**, puts both into one number:

$$
F_1 = \frac{2 \times \text{precision} \times \text{recall}}{\text{precision} + \text{recall}}
$$

It isn't the normal average. That would be a good 50% for "always yes", with 1% and 100%. F1 stays close to the smaller one, and gives 2%. So you can only get a high F1 if both are high.

### What does a mistake cost?

F1 is handy for comparing models. But it acts as if both mistakes were equally bad, and they hardly ever are. A missed tumour is worse than one examination too many. A real mail in the spam folder is worse than one spam mail in the inbox.

So say what each mistake costs, and take the cheapest line:

```text
a miss costs   an alarm costs   cheapest line   caught   alarms
           1                1            0.62       40        9
           5                1            0.18       74       60
          20                1            0.03       92      308
         100                1            0.01       98      666
```

You can even work it out. With the probability $p$ of fraud, saying no costs $p \times \text{miss}$ on average, and saying yes costs $(1 - p) \times \text{alarm}$. Saying yes is cheaper as soon as

$$
p > \frac{\text{alarm}}{\text{alarm} + \text{miss}}
$$

For 5 to 1, that's $\frac{1}{6} = 0.17$, and the table found 0.18. This only works if the probabilities are honest: of all payments with 20%, about 20% have to be fraud. That's called being **calibrated**. Many models aren't, so check it before you rely on it.

And choose the line with the [second part](/ai/learning-from-data/14-train-validate-test) of your data. It's a choice like any other.

## All lines at once

How good is a model, no matter where the line is? Draw one point for each line:

<play-roc />

On the left is the **ROC curve**. The further it bulges to the top left, the better. The area below it has a simple meaning: draw one fraud and one good payment, and the area is the chance that the fraud has the higher score. A coin gets 0.5. The payments above reach 0.986.

That sounds nearly perfect. But the curve on the left doesn't know that fraud is rare. It counts the alarms **among the good ones**. 1% of them sounds like little, but with 9,898 good payments, it's 99 false alarms, about as many as there are frauds. The curve on the right shows precision, and there you see it at once.

Here's the same model once more, always with the line at a half, while fraud gets rarer:

```text
fraud      always no   the model   precision   recall
50.0%         49.9%       93.4%       93.4%    93.3%
10.0%         89.9%       96.6%       87.7%    77.6%
 1.0%         99.0%       99.4%       81.9%    47.4%
 0.2%         99.8%       99.8%       75.9%    30.8%
```

The payments look just as different as before. But the rarer something is, the more evidence it takes to believe it. That's [Bayes' rule](/ai/statistics/09-bayes-rule). And the accuracy gets better and better, while the model finds less and less. In the last line, it's no better than saying no every time.

So if somebody tells you "our AI is 99% accurate", ask two questions. How rare is it? And what does "always no" get?

::: tip Try it
In the second figure, find the line with a recall of at least 90%. How high is the precision there? And then the other way round: precision at least 90%, and what's left of the recall?
:::

## In the project

Four counters, and everything else follows from them. If a model never says yes, there's no precision, since you can't divide by 0. Here it counts as 0:

<<< @/code/projects/ai/steps/17-precision-and-recall/src/rare.zig#counts

The area goes through all pairs, just as it's defined. And the cheapest line simply tries out every hundredth one, from just below 0 to 1. Both ends matter: a payment counts as caught when its score is *above* the line, so a line of 1 is what it takes to call nothing fraud, and only a line below 0 calls everything fraud. On some sets one of those two is the cheapest answer there is.

<<< @/code/projects/ai/steps/17-precision-and-recall/src/rare.zig#area

<<< @/code/projects/ai/steps/17-precision-and-recall/src/rare.zig#cheapest

```sh
zig build run -- stream   # one payment after the other, counted
zig build run -- line     # the line moves through two heaps
zig build run -- curve    # the ROC curve, for better and better models
```

<<< @/code/projects/ai/steps/17-precision-and-recall/src/main.zig#line

The second test is the beginning of this page: 99% right, and a recall of 0:

<<< @/code/projects/ai/steps/17-precision-and-recall/src/rare.zig#test

`rare.zig` is new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/17-precision-and-recall`.

::: code-group
<<< @/code/projects/ai/steps/17-precision-and-recall/src/rare.zig [rare.zig]
<<< @/code/projects/ai/steps/17-precision-and-recall/src/main.zig [main.zig]
:::

That's the end of this stage. You can now fit a model, choose between several, notice when one has learned the noise, and report honestly how good it is. All of that stays the same when the models get larger.

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/learning-from-data/17-precision-and-recall) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
