---
title: "Bayes' rule"
description: "What evidence does to a belief: why most alarms can be false, how several pieces of evidence add up, and a spam filter that counts words."
group: "Statistics"
order: 2
step: 09-bayes-rule
---

# Bayes' rule

Suppose 1% of all riders are doped. A test catches 9 out of 10 of them. Among the clean ones, it sounds a false alarm for 5 out of 100. Now it sounds the alarm for a rider. How likely is it that this rider is doped?

Most people say 90%. It's 15%. If you see why, you've understood this step.

## Count the riders

Don't think in percent. Take 1000 riders:

- **10** of them are doped. The test catches **9**.
- **990** are clean. For 5% of them it sounds an alarm all the same, that's about **50**.

So there are 59 alarms, and only 9 of those riders are doped: $\frac{9}{59} \approx 15\%$. The test isn't bad. But there are so many clean riders that even a few mistakes among them are more than all the doped ones together.

<play-alarm />

## The rule

There are two questions here, and they're easily mixed up:

- How likely is an alarm, **if** the rider is doped? 90%.
- How likely is it that the rider is doped, **if** there's an alarm? 15%.

"How likely is A, if B is true" is written $P(A \mid B)$, with a line that you read as "given". It's called a **conditional probability**. Turning it round takes what you've just done with the riders:

$$
P(\text{doped} \mid \text{alarm}) = \frac{P(\text{alarm} \mid \text{doped}) \times P(\text{doped})}{P(\text{alarm})} = \frac{0.9 \times 0.01}{0.9 \times 0.01 + 0.05 \times 0.99} = 0.154
$$

Above are the riders with an alarm who are doped. Below are all riders with an alarm. That's **Bayes' rule**. Its parts have names:

- $P(\text{doped})$ is what you believed before you knew anything: the **prior**.
- $P(\text{alarm} \mid \text{doped})$ says how well the evidence fits: the **likelihood**.
- $P(\text{doped} \mid \text{alarm})$ is what you believe afterwards: the **posterior**.

```text
doped before    after an alarm    after a second one
        0.1%              1.8%                 24.5%
        1.0%             15.4%                 76.6%
       10.0%             66.7%                 97.3%
       50.0%             94.7%                 99.7%
```

The same alarm means something quite different, depending on what you knew before. If somebody only tells you how good a test is, ask how rare the thing is that it looks for.

## Evidence adds up

What if you test the same rider again? Then the 15.4% is what you believe before, and you use the rule once more. After a second alarm it's 76.6%.

<play-belief />

It gets simpler if you count in **odds**: how many times as likely is yes as no? At first they are 1 to 99. An alarm turns up 0.9 / 0.05 = 18 times as often with a doped rider as with a clean one. So multiply the odds by 18:

$$
\frac{1}{99} \times 18 \times 18 = \frac{324}{99} = 3.27
$$

3.27 to 1, that's $\frac{3.27}{4.27} = 76.6\%$. And multiplying becomes adding if you take [logarithms](/ai/maths-for-ai/01-functions-and-graphs). So each piece of evidence has a **weight**, above 0 for yes, below 0 for no. You add up all weights, and at the end you turn the sum back into a probability $p$:

$$
p = \frac{1}{1 + e^{-\text{sum}}}
$$

Look at that again. Weights added up, and then a curve that turns the sum into a number from 0 to 1. That's a [neuron](/projects/neural-network/01-a-neuron), nearly. In the next stage, one will learn such weights by itself.

This has one condition: the pieces of evidence mustn't depend on each other. If the test goes wrong because of something the rider eats each morning, the second alarm tells you nothing new.

## A spam filter that counts words

Now to mails. Is a mail with the word *click* spam? Again it's a question the wrong way round. What you can count is how often *click* is in spam, and how often in real mails. Bayes' rule turns it round.

Here are 60 short mails to a cycling club, 36 real ones and 24 spam. The filter learns from 40 of them. It counts each word, once for spam and once for real mails. A word's weight is the logarithm of how many times as large its share is in spam:

$$
\text{weight} = \ln \frac{\text{share in spam}}{\text{share in real mails}}
$$

```text
word       weight
click        2.54
money        1.62
free         1.84
your         0.42
the         -1.76
ride        -1.56
race        -1.15
```

*click* speaks for spam, *ride* against it. And *the* as well! Nobody would have thought of that. These spam mails hardly use it. The filter doesn't understand a word. It only counts.

For a whole mail, it adds up the weights of all its words:

<play-mail />

It pretends that the words don't depend on each other. That's obviously wrong: after *click* there's often *here*. That's why it's called **naive Bayes**. It works surprisingly well all the same, since it's enough if the sum ends up on the correct side. But don't trust its percentages: because it counts such pairs twice, it's far too sure.

### The word that was never there

*money* isn't in any real mail. So its share there is 0, and its weight is the logarithm of something divided by 0: infinite. A single word would decide everything, just because it's missing in 24 mails. So pretend that you've seen each word **once more** on both sides than you really have. Then no share is ever 0. It's an old trick of Laplace's, and language models that count words need it too.

### Does it work?

You learn that only from mails it has never seen. These are the 20 others:

```text
spam?   mails it has never seen
  1.1%  training is moved to thursday because of the rain
  0.2%  the coach wants the times from last week
  2.4%  please pay the club fee before the end of march
  ...
  4.8%  the winner gets a free coffee at the shop
  ...
 99.7%  win money fast with this secret trick
 91.0%  this secret trick makes you rich fast
 90.3%  get rich at home click here for the secret
20 of 20 right
```

All 20 are right, and even the free coffee doesn't fool it. If it always said "real", it would be 12 of 20.

Don't be too impressed, though. I made these mails up, and the spam in them is easy to tell. Real spammers know such filters, and write *the* and *ride* into their mails. And 20 mails are few. How much 20 out of 20 tells you is a question for the last step of this stage.

::: tip Try it
It rains on 20% of all days. When it rains, there were clouds in the morning on 90% of those days. On dry days, there were clouds on 30%. You see clouds this morning. How likely is rain? Count 100 days.
:::

## In the project

The rule is three lines:

<<< @/code/projects/ai/steps/09-bayes-rule/src/bayes.zig#rule

The filter keeps a list of words, with how often each was seen on both sides. `learn` counts, `weight` compares, and `chance` adds up:

<<< @/code/projects/ai/steps/09-bayes-rule/src/bayes.zig#filter

```sh
zig build run -- riders   # one rider after another walks through the test
zig build run -- again    # the same rider, tested 12 times
zig build run -- mail     # reads mails word by word
```

<<< @/code/projects/ai/steps/09-bayes-rule/src/main.zig#mail

The tests compare the rule with a million riders by chance. They also show that adding logarithms does the same, and that the filter beats "always real" on mails it doesn't know:

<<< @/code/projects/ai/steps/09-bayes-rule/src/bayes.zig#test

`bayes.zig` and `mail.zig` are new in this step, and `main.zig` changed. The other files are the same as before. All of them are in `code/projects/ai/steps/09-bayes-rule`.

::: code-group
<<< @/code/projects/ai/steps/09-bayes-rule/src/bayes.zig [bayes.zig]
<<< @/code/projects/ai/steps/09-bayes-rule/src/mail.zig [mail.zig]
<<< @/code/projects/ai/steps/09-bayes-rule/src/main.zig [main.zig]
:::

::: tip Check your understanding
Done reading? [Take the lesson →](/learn/statistics/09-bayes-rule) Quizzes on what you just read, a snippet to predict, a bug
to fix, and this step to build yourself.
:::
